package com.msafe.rag;

import com.msafe.compliance.PersonnelController;
import com.msafe.config.MsafeProperties;
import com.msafe.domain.AlertEntity;
import com.msafe.domain.EnvironmentReadingEntity;
import com.msafe.domain.HelmetStatusEntity;
import com.msafe.domain.PpeEntryLogEntity;
import com.msafe.domain.Role;
import com.msafe.domain.WearableReadingEntity;
import com.msafe.domain.WorkerEntity;
import com.msafe.domain.repo.AlertRepository;
import com.msafe.domain.repo.EnvironmentReadingRepository;
import com.msafe.domain.repo.HelmetStatusRepository;
import com.msafe.domain.repo.PpeEntryLogRepository;
import com.msafe.domain.repo.WearableReadingRepository;
import com.msafe.domain.repo.WorkerRepository;
import com.msafe.security.MsafePrincipal;
import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.time.format.DateTimeFormatter;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;
import java.util.Set;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import java.util.stream.Collectors;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;

@Service
public class KnowledgeBaseService {

    private static final Logger log = LoggerFactory.getLogger(KnowledgeBaseService.class);
    private static final int MAX_CHUNK_WORDS = 150;
    private static final List<String> ZONES = List.of("zone-a", "zone-b", "zone-c", "zone-d");
    private static final DateTimeFormatter UTC_FMT = DateTimeFormatter.ofPattern("yyyy-MM-dd HH:mm 'UTC'").withZone(ZoneOffset.UTC);

    public record Retrieval(List<Bm25Index.SearchHit> hits, double topScore) {}

    private final Path knowledgeDir;
    private final WorkerRepository workerRepository;
    private final PpeEntryLogRepository ppeRepository;
    private final WearableReadingRepository wearableRepository;
    private final HelmetStatusRepository helmetRepository;
    private final EnvironmentReadingRepository environmentRepository;
    private final AlertRepository alertRepository;
    private volatile List<Bm25Index.KnowledgeDoc> cachedDocs;

    public KnowledgeBaseService(
        MsafeProperties properties,
        WorkerRepository workerRepository,
        PpeEntryLogRepository ppeRepository,
        WearableReadingRepository wearableRepository,
        HelmetStatusRepository helmetRepository,
        EnvironmentReadingRepository environmentRepository,
        AlertRepository alertRepository
    ) {
        String dir = properties.rag() != null && properties.rag().knowledgeDir() != null
            ? properties.rag().knowledgeDir()
            : "../knowledge";
        this.knowledgeDir = Path.of(dir).normalize();
        this.workerRepository = workerRepository;
        this.ppeRepository = ppeRepository;
        this.wearableRepository = wearableRepository;
        this.helmetRepository = helmetRepository;
        this.environmentRepository = environmentRepository;
        this.alertRepository = alertRepository;
    }

    public Retrieval retrieve(MsafePrincipal viewer, String query, int k) {
        List<Bm25Index.KnowledgeDoc> docs = new ArrayList<>(loadStaticDocs());
        docs.addAll(buildDatabaseDocs(viewer));
        List<Bm25Index.SearchHit> hits = new Bm25Index(docs).search(query, k);
        double top = hits.isEmpty() ? 0.0 : hits.get(0).score();
        return new Retrieval(hits, top);
    }

    public List<WorkerEntity> visibleWorkers(MsafePrincipal viewer) {
        if (viewer.role() == Role.MINE_WORKER) {
            return workerRepository.findByWorkerIdIgnoreCase(viewer.id()).map(List::of).orElse(List.of());
        }
        if (viewer.role() == Role.SHIFT_INCHARGE && viewer.shift() != null) {
            return workerRepository.findAll().stream()
                .filter(w -> PersonnelController.sameShift(viewer.shift(), w.getShift()))
                .toList();
        }
        return workerRepository.findAll();
    }

    private List<Bm25Index.KnowledgeDoc> loadStaticDocs() {
        if (cachedDocs != null) return cachedDocs;
        List<Bm25Index.KnowledgeDoc> list = new ArrayList<>();
        try {
            if (Files.isDirectory(knowledgeDir)) {
                try (var stream = Files.list(knowledgeDir)) {
                    List<Path> files = stream.filter(p -> p.toString().endsWith(".md")).sorted().toList();
                    for (Path file : files) {
                        list.addAll(chunkMarkdown(file.getFileName().toString(), Files.readString(file)));
                    }
                }
            }
        } catch (IOException ex) {
            log.warn("Could not load knowledge folder {}: {}", knowledgeDir, ex.getMessage());
        }
        cachedDocs = list;
        return list;
    }

    private List<Bm25Index.KnowledgeDoc> chunkMarkdown(String file, String raw) {
        Matcher titleMatch = Pattern.compile("^#\\s+(.+)$", Pattern.MULTILINE).matcher(raw);
        String docTitle = titleMatch.find() ? titleMatch.group(1).trim() : file;
        String[] sections = raw.split("(?m)^##\\s+");
        List<Bm25Index.KnowledgeDoc> chunks = new ArrayList<>();

        for (int i = 0; i < sections.length; i++) {
            String body = i == 0 ? sections[i].replaceFirst("^#\\s+.+\\R?", "") : sections[i];
            String heading = "";
            String text = body;
            if (i > 0) {
                int nl = body.indexOf('\n');
                heading = (nl >= 0 ? body.substring(0, nl) : body).trim();
                text = nl >= 0 ? body.substring(nl + 1) : "";
            }
            List<String> paras = Arrays.stream(text.split("\\R\\s*\\R")).map(String::trim).filter(s -> !s.isBlank()).toList();
            if (paras.isEmpty()) continue;

            List<String> cur = new ArrayList<>();
            int words = 0;
            for (String p : paras) {
                int w = p.split("\\s+").length;
                if (words + w > MAX_CHUNK_WORDS && !cur.isEmpty()) {
                    chunks.add(new Bm25Index.KnowledgeDoc(
                        file + "#" + chunks.size(),
                        heading.isBlank() ? docTitle : docTitle + " - " + heading,
                        "document",
                        String.join("\n\n", cur)
                    ));
                    cur.clear();
                    words = 0;
                }
                cur.add(p);
                words += w;
            }
            if (!cur.isEmpty()) {
                chunks.add(new Bm25Index.KnowledgeDoc(
                    file + "#" + chunks.size(),
                    heading.isBlank() ? docTitle : docTitle + " - " + heading,
                    "document",
                    String.join("\n\n", cur)
                ));
            }
        }
        return chunks;
    }

    private List<Bm25Index.KnowledgeDoc> buildDatabaseDocs(MsafePrincipal viewer) {
        List<Bm25Index.KnowledgeDoc> docs = new ArrayList<>();
        List<WorkerEntity> workers = visibleWorkers(viewer);
        Instant monthAgo = Instant.now().minus(30, ChronoUnit.DAYS);

        for (WorkerEntity w : workers) {
            List<PpeEntryLogEntity> scans = ppeRepository.findByWorkerIdOrderByScannedAtDesc(w.getWorkerId());
            List<PpeEntryLogEntity> bad = scans.stream().filter(s -> !s.isCompliant()).toList();
            long compliantDays = scans.stream().filter(PpeEntryLogEntity::isCompliant)
                .map(s -> LocalDate.ofInstant(s.getScannedAt(), ZoneOffset.UTC)).distinct().count();
            long badDays = bad.stream()
                .map(s -> LocalDate.ofInstant(s.getScannedAt(), ZoneOffset.UTC)).distinct().count();

            List<PpeEntryLogEntity> monthScans = scans.stream().filter(s -> s.getScannedAt().isAfter(monthAgo)).toList();
            long monthBad = monthScans.stream().filter(s -> !s.isCompliant()).count();
            long monthBadDays = monthScans.stream().filter(s -> !s.isCompliant())
                .map(s -> LocalDate.ofInstant(s.getScannedAt(), ZoneOffset.UTC)).distinct().count();

            PpeEntryLogEntity lastBad = bad.isEmpty() ? null : bad.get(0);
            WearableReadingEntity v = wearableRepository.findFirstByWorkerIdOrderByRecordedAtDesc(w.getWorkerId()).orElse(null);
            HelmetStatusEntity h = helmetRepository.findFirstByWorkerIdOrderByRecordedAtDesc(w.getWorkerId()).orElse(null);
            long alertsCount = alertRepository.findByWorkerIdAndCreatedAtAfterOrderByCreatedAtDesc(w.getWorkerId(), Instant.EPOCH).size();

            StringBuilder sb = new StringBuilder();
            sb.append(String.format("Worker %s, name %s. Shift: %s. Zone: %s. Status: %s. RFID tag %s. ",
                w.getWorkerId(), w.getName(), w.getShift(), w.getAssignedZone(), w.getStatus(), w.getRfidTag()));
            sb.append(String.format("PPE entry scans, all records: %d total, %d compliant, %d non-compliant. Days with compliant scan: %d. Non-compliance days: %d. ",
                scans.size(), scans.size() - bad.size(), bad.size(), compliantDays, badDays));
            sb.append(String.format("PPE entry scans, last 30 days: %d total, %d non-compliant, non-compliance days %d. ",
                monthScans.size(), monthBad, monthBadDays));
            if (lastBad != null) {
                sb.append(String.format("Last non-compliance: %s, missing %s (%s). ",
                    UTC_FMT.format(lastBad.getScannedAt()), String.join(", ", lastBad.missingItems()), lastBad.getIncidentReason()));
            } else {
                sb.append("No non-compliant scans on record. ");
            }
            if (v != null) {
                sb.append(String.format("Latest vitals: heart rate %d bpm, SpO2 %d percent, fall detected %s, SOS %s, recorded %s. ",
                    v.getHeartRate(), v.getSpo2(), v.isFallDetected() ? "yes" : "no", v.isSosTriggered() ? "active" : "not active", UTC_FMT.format(v.getRecordedAt())));
            }
            if (h != null) {
                sb.append("Helmet currently worn: ").append(h.isHelmetWorn() ? "yes. " : "no. ");
            }
            sb.append("Alerts on record: ").append(alertsCount).append('.');

            docs.add(new Bm25Index.KnowledgeDoc("db-worker-" + w.getWorkerId(), "Worker record " + w.getWorkerId() + " " + w.getName(), "database", sb.toString()));
        }

        for (String z : ZONES) {
            EnvironmentReadingEntity env = environmentRepository.findFirstByZoneIdOrderByRecordedAtDesc(z).orElse(null);
            if (env == null) continue;
            String label = (env.isFlameDetected() || env.getMq4() > 380 || env.getMq7() > 180) ? "critical"
                : ((env.getMq4() > 250 || env.getMq2() > 400 || env.getTemperature() > 44) ? "warning" : "safe");
            docs.add(new Bm25Index.KnowledgeDoc(
                "db-zone-" + z,
                "Latest gas reading " + z,
                "database",
                String.format("%s latest reading at %s: methane MQ4 %.1f ppm, carbon monoxide MQ7 %.1f ppm, smoke MQ2 %.1f ppm, flammable MQ9 %.1f, air quality MQ135 %.1f, temperature %.1f C, flame %s. Status label: %s.",
                    z, UTC_FMT.format(env.getRecordedAt()), env.getMq4(), env.getMq7(), env.getMq2(), env.getMq9(), env.getMq135(), env.getTemperature(), env.isFlameDetected() ? "detected" : "not detected", label)
            ));
        }

        if (viewer.isStaff()) {
            Set<String> visibleIds = workers.stream().map(WorkerEntity::getWorkerId).collect(Collectors.toSet());
            List<AlertEntity> alerts = alertRepository.findTop50ByOrderByCreatedAtDesc().stream()
                .filter(a -> viewer.role() != Role.SHIFT_INCHARGE || a.getWorkerId() == null || visibleIds.contains(a.getWorkerId()))
                .limit(15)
                .toList();
            String alertsText = alerts.isEmpty() ? "There are no alerts on record."
                : "Most recent alerts, newest first. " + alerts.stream()
                    .map(a -> String.format("%s %s %s %s %s: %s",
                        UTC_FMT.format(a.getCreatedAt()), a.getSeverity(), a.getType(),
                        a.getWorkerId() != null ? "worker " + a.getWorkerId() : "",
                        a.isResolved() ? "resolved" : "open", a.getMessage()))
                    .collect(Collectors.joining(" | "));
            docs.add(new Bm25Index.KnowledgeDoc("db-alerts", "Recent alerts register", "database", alertsText));

            List<PpeEntryLogEntity> allScans = ppeRepository.findAll().stream()
                .filter(s -> visibleIds.contains(s.getWorkerId())).toList();
            long bad = allScans.stream().filter(s -> !s.isCompliant()).count();
            long rate = allScans.isEmpty() ? 100 : Math.round(((allScans.size() - bad) * 100.0) / allScans.size());
            docs.add(new Bm25Index.KnowledgeDoc(
                "db-summary",
                "Mine summary statistics",
                "database",
                String.format("Registered workers in scope: %d. PPE entry scans on record: %d, non-compliant %d, compliance rate %d percent. Open alerts: %d.",
                    workers.size(), allScans.size(), bad, rate, alertRepository.findByResolvedFalseOrderByCreatedAtDesc().size())
            ));
        }

        return docs;
    }
}
