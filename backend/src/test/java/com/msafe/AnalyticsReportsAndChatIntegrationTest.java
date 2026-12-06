package com.msafe;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.nio.charset.StandardCharsets;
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
class AnalyticsReportsAndChatIntegrationTest {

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
    void personnelCreationAndStatusSummaryEnforceRbac() throws Exception {
        String workerToken = login("mine_worker", "W001");
        String officerToken = login("safety_officer", "SO001");
        String managerToken = login("mine_manager", "MM001");

        // Worker cannot create workers
        mockMvc.perform(post("/api/workers")
                .header("Authorization", "Bearer " + workerToken)
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"name\":\"Test Miner\",\"shift\":\"Shift A (06:00 - 14:00)\",\"assigned_zone\":\"zone-a\"}"))
            .andExpect(status().isForbidden());

        // Safety Officer can create workers
        mockMvc.perform(post("/api/workers")
                .header("Authorization", "Bearer " + officerToken)
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"worker_id\":\"WM-9901\",\"name\":\"Rohan Das\",\"shift\":\"Shift A (06:00 - 14:00)\",\"assigned_zone\":\"zone-b\"}"))
            .andExpect(status().isCreated())
            .andExpect(jsonPath("$.worker.worker_id").value("WM-9901"));

        // Safety Officer cannot create another Safety Officer
        mockMvc.perform(post("/api/staff")
                .header("Authorization", "Bearer " + officerToken)
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"role\":\"safety_officer\",\"staff_id\":\"SO099\",\"name\":\"Unauthorized Officer\"}"))
            .andExpect(status().isForbidden());

        // Mine Manager can create Safety Officer
        mockMvc.perform(post("/api/staff")
                .header("Authorization", "Bearer " + managerToken)
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"role\":\"safety_officer\",\"staff_id\":\"SO002\",\"name\":\"Inspector Verma\"}"))
            .andExpect(status().isCreated())
            .andExpect(jsonPath("$.staff.id").value("SO002"));

        // Worker status summary includes dynamic achievements
        mockMvc.perform(get("/api/worker/W001/status-summary")
                .header("Authorization", "Bearer " + workerToken))
            .andExpect(status().isOk())
            .andExpect(jsonPath("$.worker_id").value("W001"))
            .andExpect(jsonPath("$.achievements.length()").value(6));
    }

    @Test
    void predictiveAnalyticsAndSupervisorNotifyWork() throws Exception {
        String officerToken = login("safety_officer", "SO001");
        String w003Token = login("mine_worker", "W003");

        mockMvc.perform(get("/api/compliance/analytics")
                .header("Authorization", "Bearer " + officerToken))
            .andExpect(status().isOk())
            .andExpect(jsonPath("$.success").value(true))
            .andExpect(jsonPath("$.repeat_offenders[0].worker_id").value("W004"))
            .andExpect(jsonPath("$.safety_champions[0].badge_level").value("GOLD"));

        // Commendation with idempotent client_event_id
        String notifyBody = "{\"client_event_id\":\"cmd-w003-1\",\"worker_id\":\"W003\",\"type\":\"COMMENDATION\"}";
        mockMvc.perform(post("/api/compliance/notify")
                .header("Authorization", "Bearer " + officerToken)
                .contentType(MediaType.APPLICATION_JSON)
                .content(notifyBody))
            .andExpect(status().isCreated())
            .andExpect(jsonPath("$.notification.type").value("COMMENDATION"));

        mockMvc.perform(post("/api/compliance/notify")
                .header("Authorization", "Bearer " + officerToken)
                .contentType(MediaType.APPLICATION_JSON)
                .content(notifyBody))
            .andExpect(status().isOk())
            .andExpect(jsonPath("$.duplicate").value(true));

        mockMvc.perform(get("/api/notifications/me")
                .header("Authorization", "Bearer " + w003Token))
            .andExpect(status().isOk())
            .andExpect(jsonPath("$.notifications[0].type").value("COMMENDATION"));
    }

    @Test
    void ragChatbotIsSupervisorOnlyAndGeneratesRoleScopedPdf() throws Exception {
        String officerToken = login("safety_officer", "SO001");
        String inchargeToken = login("shift_incharge", "SI001");
        String workerToken = login("mine_worker", "W001");

        // Workers are denied chatbot access
        mockMvc.perform(post("/api/chat")
                .header("Authorization", "Bearer " + workerToken)
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"message\":\"What are the methane alert limits?\"}"))
            .andExpect(status().isForbidden());

        // Shift In-Charge can query SOPs via BM25
        mockMvc.perform(post("/api/chat")
                .header("Authorization", "Bearer " + inchargeToken)
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"message\":\"What are the methane alert limits?\"}"))
            .andExpect(status().isOk())
            .andExpect(jsonPath("$.mode").value("retrieval"))
            .andExpect(jsonPath("$.sources").isNotEmpty());

        // Shift In-Charge cannot generate statutory register
        mockMvc.perform(post("/api/chat")
                .header("Authorization", "Bearer " + inchargeToken)
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"message\":\"generate the statutory PPE register for this month\"}"))
            .andExpect(status().isOk())
            .andExpect(jsonPath("$.report").doesNotExist());

        // Summary includes 7-item PPE breakdown and 7-day trend
        mockMvc.perform(get("/api/reports/summary?period=monthly")
                .header("Authorization", "Bearer " + officerToken))
            .andExpect(status().isOk())
            .andExpect(jsonPath("$.ppe_item_breakdown.length()").value(7))
            .andExpect(jsonPath("$.daily_trend.length()").value(7));

        // Safety Officer generates statutory PPE PDF report and downloads it
        MvcResult chatRes = mockMvc.perform(post("/api/chat")
                .header("Authorization", "Bearer " + officerToken)
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"message\":\"generate the statutory PPE register for this month\"}"))
            .andExpect(status().isOk())
            .andExpect(jsonPath("$.report.type").value("ppe_compliance_statutory"))
            .andReturn();

        JsonNode json = objectMapper.readTree(chatRes.getResponse().getContentAsString());
        String reportId = json.get("report").get("id").asText();

        MvcResult pdfRes = mockMvc.perform(get("/api/chat/reports/" + reportId + "/pdf")
                .header("Authorization", "Bearer " + officerToken))
            .andExpect(status().isOk())
            .andExpect(content().contentType(MediaType.APPLICATION_PDF))
            .andReturn();

        byte[] pdfBytes = pdfRes.getResponse().getContentAsByteArray();
        assertThat(new String(pdfBytes, 0, 5, StandardCharsets.US_ASCII)).isEqualTo("%PDF-");

        // Worker cannot download officer's PDF report (403 Forbidden)
        mockMvc.perform(get("/api/chat/reports/" + reportId + "/pdf")
                .header("Authorization", "Bearer " + workerToken))
            .andExpect(status().isForbidden());

        // Shift In-Charge cannot download another user's PDF report (404 Not Found)
        mockMvc.perform(get("/api/chat/reports/" + reportId + "/pdf")
                .header("Authorization", "Bearer " + inchargeToken))
            .andExpect(status().isNotFound());
    }
}
