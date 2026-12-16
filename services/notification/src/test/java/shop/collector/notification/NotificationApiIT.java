package shop.collector.notification;

import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.math.BigDecimal;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;

/** Tests d'intégration : événements reçus -> notifications visibles par le bon utilisateur. */
@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
class NotificationApiIT {

    @Autowired
    private MockMvc mvc;

    @Autowired
    private EventListeners listeners;

    @Test
    void chaqueUtilisateurVoitSesNotifications() throws Exception {
        listeners.onUserRegistered(new Events.UserRegistered("u1", "a@example.com", "Alice"));
        listeners.onItemPublished(new Events.ItemPublished(5, "Vinyle", new BigDecimal("350.00"), "u2"));
        listeners.onOrderPaid(new Events.OrderPaid(9, 5, "Vinyle", "u1", "u2",
                new BigDecimal("350.00"), new BigDecimal("17.50"), new BigDecimal("332.50")));

        mvc.perform(get("/api/notifications").with(jwt().jwt(j -> j.subject("u1"))))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.length()").value(2))
                .andExpect(jsonPath("$[0].message").value("Commande confirmée : « Vinyle » pour 350,00 €."))
                .andExpect(jsonPath("$[1].message").value("Bienvenue sur Collector.shop, Alice !"));

        mvc.perform(get("/api/notifications").with(jwt().jwt(j -> j.subject("u2"))))
                .andExpect(jsonPath("$.length()").value(2))
                .andExpect(jsonPath("$[0].message").value(
                        "Votre article « Vinyle » est vendu. Vous recevrez 332,50 € (commission Collector : 17,50 €)."));
    }

    @Test
    void sansJetonDonne401() throws Exception {
        mvc.perform(get("/api/notifications")).andExpect(status().isUnauthorized());
    }

    @Test
    void healthRepondUp() throws Exception {
        mvc.perform(get("/actuator/health/liveness")).andExpect(status().isOk());
    }
}
