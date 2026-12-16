package shop.collector.identity;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.verify;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.jayway.jsonpath.JsonPath;
import org.junit.jupiter.api.Test;
import org.springframework.amqp.AmqpConnectException;
import org.springframework.amqp.rabbit.core.RabbitTemplate;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.MediaType;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

/** Tests d'intégration : le service démarre (base H2), on appelle l'API HTTP. */
@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
class AuthApiIT {

    @Autowired
    private MockMvc mvc;

    @Autowired
    private JwtDecoder jwtDecoder;

    @MockitoBean
    private RabbitTemplate rabbit;

    private void register(String email, String password) throws Exception {
        mvc.perform(post("/api/auth/register").contentType(MediaType.APPLICATION_JSON)
                .content("{\"email\":\"%s\",\"password\":\"%s\",\"displayName\":\"Alice\"}".formatted(email, password)))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.role").value("USER"))
                // Le hash du mot de passe ne sort jamais du service.
                .andExpect(jsonPath("$.passwordHash").doesNotExist());
    }

    private String login(String email, String password) throws Exception {
        String body = mvc.perform(post("/api/auth/login").contentType(MediaType.APPLICATION_JSON)
                .content("{\"email\":\"%s\",\"password\":\"%s\"}".formatted(email, password)))
                .andExpect(status().isOk())
                .andReturn().getResponse().getContentAsString();
        return JsonPath.read(body, "$.token");
    }

    @Test
    void inscriptionPuisConnexionDonneUnJetonValide() throws Exception {
        register("Alice@Example.com", "motdepasse-alice");

        // Événement publié sur le bus pour les autres services.
        verify(rabbit).convertAndSend(eq("collector.events"), eq("user.registered"),
                any(EventPublisher.UserRegistered.class));

        // L'e-mail est normalisé (majuscules ignorées).
        String token = login("alice@example.com", "motdepasse-alice");
        Jwt jwt = jwtDecoder.decode(token);
        assertThat(jwt.getClaimAsString("iss")).isEqualTo("collector-identity");
        assertThat(jwt.getClaimAsStringList("roles")).containsExactly("USER");
        assertThat(jwt.getClaimAsString("name")).isEqualTo("Alice");

        mvc.perform(get("/api/auth/me").header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.email").value("alice@example.com"));
    }

    @Test
    void emailDejaPrisDonne409() throws Exception {
        register("bob@example.com", "motdepasse-bob");
        mvc.perform(post("/api/auth/register").contentType(MediaType.APPLICATION_JSON)
                .content("{\"email\":\"bob@example.com\",\"password\":\"autre-mdp-123\",\"displayName\":\"Bob\"}"))
                .andExpect(status().isConflict());
    }

    @Test
    void mauvaisMotDePasseDonne401() throws Exception {
        register("carol@example.com", "motdepasse-carol");
        mvc.perform(post("/api/auth/login").contentType(MediaType.APPLICATION_JSON)
                .content("{\"email\":\"carol@example.com\",\"password\":\"faux-mot-de-passe\"}"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.detail").value("E-mail ou mot de passe incorrect"));
        // Compte inconnu : même réponse.
        mvc.perform(post("/api/auth/login").contentType(MediaType.APPLICATION_JSON)
                .content("{\"email\":\"inconnu@example.com\",\"password\":\"faux-mot-de-passe\"}"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.detail").value("E-mail ou mot de passe incorrect"));
    }

    @Test
    void donneesInvalidesDonne400() throws Exception {
        mvc.perform(post("/api/auth/register").contentType(MediaType.APPLICATION_JSON)
                .content("{\"email\":\"pas-un-email\",\"password\":\"court\",\"displayName\":\"\"}"))
                .andExpect(status().isBadRequest());
    }

    @Test
    void busEnPanneNeBloquePasInscription() throws Exception {
        doThrow(new AmqpConnectException(new RuntimeException("bus coupé"))).when(rabbit)
                .convertAndSend(eq("collector.events"), eq("user.registered"), any(Object.class));
        register("dave@example.com", "motdepasse-dave");
    }

    @Test
    void compteAdminCreeAuDemarrage() throws Exception {
        String token = login("admin@collector.test", "admin-tres-secret");
        assertThat(jwtDecoder.decode(token).getClaimAsStringList("roles")).containsExactly("ADMIN");
    }

    @Test
    void meSansJetonDonne401() throws Exception {
        mvc.perform(get("/api/auth/me")).andExpect(status().isUnauthorized());
        mvc.perform(get("/api/auth/me").header("Authorization", "Bearer faux.jeton.jwt"))
                .andExpect(status().isUnauthorized());
    }

    @Test
    void jwksPubliePasLaClePrivee() throws Exception {
        mvc.perform(get("/api/auth/jwks"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.keys[0].kty").value("RSA"))
                .andExpect(jsonPath("$.keys[0].n").exists())
                .andExpect(jsonPath("$.keys[0].d").doesNotExist());
    }

    @Test
    void healthRepondUp() throws Exception {
        mvc.perform(get("/actuator/health/liveness")).andExpect(status().isOk());
        mvc.perform(get("/actuator/env")).andExpect(status().isUnauthorized());
    }
}
