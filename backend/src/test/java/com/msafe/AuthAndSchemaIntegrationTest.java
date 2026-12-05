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
class AuthAndSchemaIntegrationTest {

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private ObjectMapper objectMapper;

    @Test
    void healthEndpointWorksWithoutAuth() throws Exception {
        mockMvc.perform(get("/api/health"))
            .andExpect(status().isOk())
            .andExpect(jsonPath("$.status").value("healthy"))
            .andExpect(jsonPath("$.version").value("2.0.0"));
    }

    @Test
    void idLoginIssuesSignedJwtAndAllowsProtectedAccess() throws Exception {
        MvcResult loginResult = mockMvc.perform(post("/api/auth/id-login")
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"role\":\"mine_worker\",\"id\":\"W001\"}"))
            .andExpect(status().isOk())
            .andExpect(jsonPath("$.success").value(true))
            .andExpect(jsonPath("$.token").isNotEmpty())
            .andExpect(jsonPath("$.user.id").value("W001"))
            .andExpect(jsonPath("$.user.name").value("Deepika"))
            .andReturn();

        JsonNode json = objectMapper.readTree(loginResult.getResponse().getContentAsString());
        String token = json.get("token").asText();

        mockMvc.perform(get("/api/auth/me")
                .header("Authorization", "Bearer " + token))
            .andExpect(status().isOk())
            .andExpect(jsonPath("$.id").value("W001"))
            .andExpect(jsonPath("$.role").value("mine_worker"));

        // Worker cannot inspect another worker's profile
        mockMvc.perform(get("/api/profile/mine_worker/W002")
                .header("Authorization", "Bearer " + token))
            .andExpect(status().isForbidden());
    }

    @Test
    void invalidIdOrRoleIsRejectedWith401() throws Exception {
        mockMvc.perform(post("/api/auth/id-login")
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"role\":\"safety_officer\",\"id\":\"W001\"}"))
            .andExpect(status().isUnauthorized());

        mockMvc.perform(get("/api/auth/me"))
            .andExpect(status().isUnauthorized());
    }
}
