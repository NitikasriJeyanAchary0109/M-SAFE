package com.msafe.domain.repo;

import com.msafe.domain.AttendanceRecordEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import java.time.LocalDate;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface AttendanceRecordRepository extends JpaRepository<AttendanceRecordEntity, UUID> {
    Optional<AttendanceRecordEntity> findByWorkerIdAndAttendanceDateAndShift(String workerId, LocalDate date, String shift);
    List<AttendanceRecordEntity> findByWorkerIdOrderByAttendanceDateDesc(String workerId);
    List<AttendanceRecordEntity> findByAttendanceDateOrderByEntryTimeDesc(LocalDate date);
    long countByWorkerIdAndAttendanceDateAfter(String workerId, LocalDate after);
}
