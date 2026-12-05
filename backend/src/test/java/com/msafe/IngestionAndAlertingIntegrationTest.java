package com.msafe;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
class IngestionAndAlertingIntegrationTest {

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private ObjectMapper objectMapper;

    private String login(String role, String id) throws Exception {
        MvcResult res = mockMvc.perform(post("/api/auth/id-login")
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"role\":\"" + role + "\",\"id\":\"" + id + "\"}"))
            .andExpect(status().isOk())
            .andReturn();
        return objectMapper.readTree(res.getResponse().getContentAsString()).get("token").asText();
    }

    @Test
    void ppeScanEnforcesComplianceMarksAttendanceAndIsIdempotent() throws Exception {
        String scanPayload = """
            {
              "scan_id": "jetson-scan-test-101",
              "worker_id": "W007",
              "worker_name": "Anita Soren",
              "helmet": true,
              "vest": true,
              "gloves": true,
              "boots": true,
              "cap_lamp": true,
              "gas_detector": true,
              "self_rescuer": true,
              "face_confidence": 0.99,
              "gate_id": "Turnstile-01",
              "gps_lat": 23.795,
              "gps_lng": 86.430,
              "geo_location": "Portal 01 Incline Shaft"
            }
            """;

        mockMvc.perform(post("/api/entry/ppe-scan")
                .contentType(MediaType.APPLICATION_JSON)
                .content(scanPayload))
            .andExpect(status().isCreated())
            .andExpect(jsonPath("$.compliant").value(true))
            .andExpect(jsonPath("$.access_granted").value(true))
            .andExpect(jsonPath("$.attendance_marked").value(true))
            .andExpect(jsonPath("$.duplicate").value(false));

        // Replaying same scan_id must be idempotent
        mockMvc.perform(post("/api/entry/ppe-scan")
                .contentType(MediaType.APPLICATION_JSON)
                .content(scanPayload))
            .andExpect(status().isCreated())
            .andExpect(jsonPath("$.duplicate").value(true));
    }

    @Test
    void nonCompliantPpeScanCreatesAlertAndRespectsRoleScoping() throws Exception {
        String badScan = """
            {
              "scan_id": "jetson-scan-bad-202",
              "worker_id": "W002",
              "worker_name": "Rajesh Kumar",
              "helmet": false,
              "vest": true,
              "gloves": true,
              "boots": true,
              "gas_detector": false,
              "gate_id": "Turnstile-02",
              "gps_lat": 23.798,
              "gps_lng": 86.435,
              "geo_location": "Portal 02 North Shaft"
            }
            """;

        mockMvc.perform(post("/api/entry/ppe-scan")
                .contentType(MediaType.APPLICATION_JSON)
                .content(badScan))
            .andExpect(status().isCreated())
            .andExpect(jsonPath("$.compliant").value(false))
            .andExpect(jsonPath("$.access_granted").value(false))
            .andExpect(jsonPath("$.missing_items[0]").value("Helmet"));

        String officerToken = login("safety_officer", "SO001");
        String workerToken = login("mine_worker", "W001");

        MvcResult alertsRes = mockMvc.perform(get("/api/alerts")
                .header("Authorization", "Bearer " + officerToken))
            .andExpect(status().isOk())
            .andExpect(jsonPath("$.alerts[0].worker_id").value("W002"))
            .andReturn();

        JsonNode alertsJson = objectMapper.readTree(alertsRes.getResponse().getContentAsString());
        String alertId = alertsJson.get("alerts").get(0).get("id").asText();

        // Worker cannot resolve supervisor alerts
        mockMvc.perform(post("/api/alerts/" + alertId + "/resolve")
                .header("Authorization", "Bearer " + workerToken)
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"resolution_note\":\"test\"}"))
            .andExpect(status().isForbidden());

        // Safety Officer can resolve alert
        mockMvc.perform(post("/api/alerts/" + alertId + "/resolve")
                .header("Authorization", "Bearer " + officerToken)
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"resolution_note\":\"Issued helmet and gas detector at Turnstile-02\"}"))
            .andExpect(status().isOk())
            .andExpect(jsonPath("$.alert.resolved").value(true));

        // Worker compliance logs are scoped strictly to own worker_id
        mockMvc.perform(get("/api/compliance/logs")
                .header("Authorization", "Bearer " + workerToken))
            .andExpect(status().isOk())
            .andExpect(jsonPath("$.logs[0].worker_id").value("W001"));
    }

    @Test
    void loraPacketBatchSyncAndSosWorkflowWork() throws Exception {
        mockMvc.perform(post("/api/lora/packet")
                .contentType(MediaType.TEXT_PLAIN)
                .content("[LoRa TX] {\"type\":\"ENV\",\"payload\":{\"zone_id\":\"zone-c\",\"mq4\":410,\"mq7\":25,\"mq2\":60,\"temperature\":32.5,\"flame_detected\":false}}"))
            .andExpect(status().isCreated())
            .andExpect(jsonPath("$.type").value("ENV"));

        mockMvc.perform(post("/api/entry/ppe-scan-batch")
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"scans\":[{\"scan_id\":\"offline-batch-1\",\"worker_id\":\"W005\",\"helmet\":true,\"vest\":true,\"gloves\":true,\"boots\":true}]}"))
            .andExpect(status().isOk())
            .andExpect(jsonPath("$.synced_count").value(1));

        String workerToken = login("mine_worker", "W001");
        String officerToken = login("safety_officer", "SO001");

        mockMvc.perform(post("/api/sos/trigger")
                .header("Authorization", "Bearer " + workerToken)
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"zone_id\":\"zone-c\"}"))
            .andExpect(status().isCreated())
            .andExpect(jsonPath("$.alert.type").value("sos"))
            .andExpect(jsonPath("$.alert.severity").value("critical"));

        mockMvc.perform(post("/api/sos/resolve")
                .header("Authorization", "Bearer " + officerToken)
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"worker_id\":\"W001\"}"))
            .andExpect(status().isOk())
            .andExpect(jsonPath("$.success").value(true));
    }
}
