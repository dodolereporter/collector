package shop.collector.catalog;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.verify;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.jayway.jsonpath.JsonPath;
import java.math.BigDecimal;
import org.junit.jupiter.api.Test;
import org.springframework.amqp.AmqpConnectException;
import org.springframework.amqp.rabbit.core.RabbitTemplate;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.MediaType;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.JwtRequestPostProcessor;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

/** Tests d'intégration du catalogue (base H2, jetons JWT simulés). */
@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
class ItemApiIT {

    @Autowired
    private MockMvc mvc;

    @Autowired
    private OrderPaidListener orderPaidListener;

    @MockitoBean
    private RabbitTemplate rabbit;

    private static JwtRequestPostProcessor user(String id, String name) {
        return jwt().jwt(j -> j.subject(id).claim("name", name)).authorities(new SimpleGrantedAuthority("ROLE_USER"));
    }

    private static JwtRequestPostProcessor admin() {
        return jwt().jwt(j -> j.subject("1")).authorities(new SimpleGrantedAuthority("ROLE_ADMIN"));
    }

    private long createItem(String sellerId, String title) throws Exception {
        String body = mvc.perform(post("/api/items").with(user(sellerId, "Vendeur " + sellerId))
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"title\":\"%s\",\"category\":\"jouets\",\"price\":42.5}".formatted(title)))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.sellerId").value(sellerId))
                .andExpect(jsonPath("$.status").value("AVAILABLE"))
                .andReturn().getResponse().getContentAsString();
        return ((Number) JsonPath.read(body, "$.id")).longValue();
    }

    @Test
    void catalogueDeDemoPublic() throws Exception {
        mvc.perform(get("/api/items").param("category", "vinyles")).andExpect(status().isOk())
                .andExpect(jsonPath("$.length()").value(1))
                .andExpect(jsonPath("$[0].title").value("Vinyle Abbey Road 1969"));
    }

    @Test
    void articleAbsentDonne404() throws Exception {
        mvc.perform(get("/api/items/999999")).andExpect(status().isNotFound());
    }

    @Test
    void publierSansJetonDonne401() throws Exception {
        mvc.perform(post("/api/items").contentType(MediaType.APPLICATION_JSON)
                .content("{\"title\":\"x\",\"category\":\"jouets\",\"price\":1}"))
                .andExpect(status().isUnauthorized());
    }

    @Test
    void publierUnArticleEnvoieUnEvenement() throws Exception {
        long id = createItem("10", "Train électrique 1950");
        mvc.perform(get("/api/items/" + id)).andExpect(status().isOk())
                .andExpect(jsonPath("$.sellerName").value("Vendeur 10"));
        verify(rabbit).convertAndSend(eq("collector.events"), eq("item.published"), any(Events.ItemPublished.class));
    }

    @Test
    void donneesInvalidesDonne400() throws Exception {
        mvc.perform(post("/api/items").with(user("10", "V")).contentType(MediaType.APPLICATION_JSON)
                .content("{\"title\":\"\",\"category\":\"<script>\",\"price\":-3}"))
                .andExpect(status().isBadRequest());
    }

    @Test
    void seulLeVendeurOuUnAdminPeutRetirer() throws Exception {
        long id = createItem("20", "Montre 1960");
        mvc.perform(delete("/api/items/" + id).with(user("21", "Autre"))).andExpect(status().isForbidden());
        mvc.perform(delete("/api/items/" + id).with(user("20", "Vendeur"))).andExpect(status().isNoContent());

        long id2 = createItem("20", "Montre 1970");
        mvc.perform(delete("/api/items/" + id2).with(admin())).andExpect(status().isNoContent());
        mvc.perform(get("/api/items/" + id2)).andExpect(status().isNotFound());
    }

    @Test
    void commandePayeeRetireArticleDuCatalogue() throws Exception {
        long id = createItem("30", "Console 1985");
        orderPaidListener.onOrderPaid(new Events.OrderPaid(1, id, "Console 1985", "31", "30",
                new BigDecimal("42.50"), new BigDecimal("2.13"), new BigDecimal("40.37")));

        mvc.perform(get("/api/items/" + id)).andExpect(jsonPath("$.status").value("SOLD"));
        mvc.perform(get("/api/items").param("category", "jouets"))
                .andExpect(jsonPath("$[?(@.id == %d)]".formatted(id)).isEmpty());
        // Un article vendu ne peut plus être retiré.
        mvc.perform(delete("/api/items/" + id).with(user("30", "Vendeur"))).andExpect(status().isConflict());
        // Événement reçu deux fois ou article inconnu : pas d'erreur.
        orderPaidListener.onOrderPaid(new Events.OrderPaid(2, 999999, "?", "31", "30",
                BigDecimal.ONE, BigDecimal.ZERO, BigDecimal.ONE));
    }

    @Test
    void busEnPanneNeBloquePasLaPublication() throws Exception {
        doThrow(new AmqpConnectException(new RuntimeException("bus coupé"))).when(rabbit)
                .convertAndSend(eq("collector.events"), eq("item.published"), any(Object.class));
        createItem("40", "Poupée 1990");
    }

    @Test
    void healthRepondUp() throws Exception {
        mvc.perform(get("/actuator/health/readiness")).andExpect(status().isOk());
    }
}
