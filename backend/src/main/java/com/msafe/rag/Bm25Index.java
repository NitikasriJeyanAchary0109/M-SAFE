package com.msafe.rag;

import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

public class Bm25Index {

    public record KnowledgeDoc(String id, String title, String source, String text) {}
    public record SearchHit(KnowledgeDoc doc, double score) {}

    private static final double K1 = 1.5;
    private static final double B = 0.75;
    private static final Pattern TOKEN_PATTERN = Pattern.compile("[a-z0-9]+(?:-[a-z0-9]+)*");
    private static final Set<String> STOPWORDS = Set.of(
        ("a an and are as at be by for from has have how i in is it its me my of on or our so that the their them there these " +
         "they this to was we were what when where which who why will with you your do does did can could should would about " +
         "any all into than then also please tell show give").split(" ")
    );

    private final List<KnowledgeDoc> docs;
    private final List<List<String>> docTokens = new ArrayList<>();
    private final List<Map<String, Integer>> termFreq = new ArrayList<>();
    private final Map<String, Integer> docFreq = new HashMap<>();
    private final double avgLen;

    public Bm25Index(List<KnowledgeDoc> docs) {
        this.docs = docs;
        int totalLen = 0;
        for (KnowledgeDoc d : docs) {
            List<String> tokens = tokenize(d.title() + " " + d.title() + " " + d.text());
            docTokens.add(tokens);
            totalLen += tokens.size();
            Map<String, Integer> tf = new HashMap<>();
            for (String t : tokens) {
                tf.merge(t, 1, Integer::sum);
            }
            termFreq.add(tf);
            for (String term : tf.keySet()) {
                docFreq.merge(term, 1, Integer::sum);
            }
        }
        this.avgLen = docs.isEmpty() ? 1.0 : (double) totalLen / docs.size();
    }

    public static List<String> tokenize(String text) {
        List<String> out = new ArrayList<>();
        if (text == null || text.isBlank()) return out;
        Matcher m = TOKEN_PATTERN.matcher(text.toLowerCase(Locale.ROOT));
        while (m.find()) {
            String w = m.group();
            List<String> parts = new ArrayList<>();
            parts.add(w);
            if (w.contains("-")) {
                for (String sub : w.split("-")) {
                    if (!sub.isBlank()) parts.add(sub);
                }
            }
            for (String p : parts) {
                if (p.isBlank() || STOPWORDS.contains(p)) continue;
                if (p.length() > 3 && p.endsWith("ies")) p = p.substring(0, p.length() - 3) + "y";
                else if (p.length() > 3 && p.endsWith("s") && !p.endsWith("ss")) p = p.substring(0, p.length() - 1);
                out.add(p);
            }
        }
        return out;
    }

    public List<SearchHit> search(String query, int k) {
        Set<String> terms = new LinkedHashSet<>(tokenize(query));
        int n = docs.size();
        List<SearchHit> hits = new ArrayList<>();

        for (int i = 0; i < n; i++) {
            Map<String, Integer> tf = termFreq.get(i);
            int len = Math.max(1, docTokens.get(i).size());
            double score = 0.0;
            for (String term : terms) {
                Integer f = tf.get(term);
                if (f == null) continue;
                int df = docFreq.getOrDefault(term, 0);
                double idf = Math.log(1.0 + (n - df + 0.5) / (df + 0.5));
                score += idf * ((f * (K1 + 1)) / (f + K1 * (1 - B + (B * len) / avgLen)));
            }
            if (score > 0) hits.add(new SearchHit(docs.get(i), score));
        }

        return hits.stream()
            .sorted(Comparator.comparingDouble(SearchHit::score).reversed())
            .limit(k)
            .toList();
    }
}
