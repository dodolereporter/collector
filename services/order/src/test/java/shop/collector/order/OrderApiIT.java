package shop.collector.order;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.math.BigDecimal;
import java.util.Optional;
import org.junit.jupiter.api.Test;
import org.springframework.amqp.AmqpConnectException;
import org.springframework.amqp.rabbit.core.RabbitTemplate;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import org.springframework.web.server.ResponseStatusException;

/** Tests d'intégration des commandes (catalogue simulé, base H2). */
@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
class OrderApiIT {

    @Autowired
    private MockMvc mvc;

    @MockitoBean
    private RabbitTemplate rabbit;

    @MockitoBean
    private CatalogClient catalog;

    private void item(long id, String sellerId, String status) {
        when(catalog.findItem(id)).thenReturn(Optional.of(
                new CatalogClient.CatalogItem(id, "Article " + id, new BigDecimal("200.00"), sellerId, status)));
    }

    private static MockHttpServletRequestBuilder buy(long itemId, String buyerId) {
        return post("/api/orders").with(jwt().jwt(j -> j.subject(buyerId)))
                .contentType(MediaType.APPLICATION_JSON).content("{\"itemId\":" + itemId + "}");
    }

    @Test
    void achatCalculeLaCommissionEtPublieOrderPaid() throws Exception {
        item(1, "seller", "AVAILABLE");
        mvc.perform(buy(1, "buyer")).andExpect(status().isCreated())
                .andExpect(jsonPath("$.commission").value(10.0))
                .andExpect(jsonPath("$.sellerAmount").value(190.0))
                .andExpect(jsonPath("$.status").value("PAID"));
        verify(rabbit).convertAndSend(eq("collector.events"), eq("order.paid"), any(Events.OrderPaid.class));

        mvc.perform(get("/api/orders").with(jwt().jwt(j -> j.subject("buyer"))))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[0].itemTitle").value("Article 1"));
        // Deuxième achat du même article : refusé.
        mvc.perform(buy(1, "other")).andExpect(status().isConflict());
    }

    @Test
    void articleDejaVenduDonne409() throws Exception {
        item(2, "seller", "SOLD");
        mvc.perform(buy(2, "buyer")).andExpect(status().isConflict());
    }

    @Test
    void acheterSonPropreArticleDonne400() throws Exception {
        item(3, "seller", "AVAILABLE");
        mvc.perform(buy(3, "seller")).andExpect(status().isBadRequest());
    }

    @Test
    void articleInconnuDonne404() throws Exception {
        when(catalog.findItem(anyLong())).thenReturn(Optional.empty());
        mvc.perform(buy(404, "buyer")).andExpect(status().isNotFound());
    }

    @Test
    void catalogueEnPanneDonne503() throws Exception {
        when(catalog.findItem(5)).thenThrow(new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE));
        mvc.perform(buy(5, "buyer")).andExpect(status().isServiceUnavailable());
    }

    @Test
    void busEnPanneNeBloquePasLAchat() throws Exception {
        item(6, "seller", "AVAILABLE");
        doThrow(new AmqpConnectException(new RuntimeException("bus coupé"))).when(rabbit)
                .convertAndSend(eq("collector.events"), eq("order.paid"), any(Object.class));
        mvc.perform(buy(6, "buyer")).andExpect(status().isCreated());
    }

    @Test
    void acheterSansJetonDonne401() throws Exception {
        mvc.perform(post("/api/orders").contentType(MediaType.APPLICATION_JSON).content("{\"itemId\":1}"))
                .andExpect(status().isUnauthorized());
    }

    @Test
    void devisPublic() throws Exception {
        mvc.perform(post("/api/orders/quote").contentType(MediaType.APPLICATION_JSON).content("{\"price\":200}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.commission").value(10.0));
        mvc.perform(post("/api/orders/quote").contentType(MediaType.APPLICATION_JSON).content("{\"price\":-1}"))
                .andExpect(status().isBadRequest());
    }

    @Test
    void healthRepondUp() throws Exception {
        mvc.perform(get("/actuator/health/liveness")).andExpect(status().isOk());
    }
}
