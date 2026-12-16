package shop.collector.api;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;

/** Tests d'intégration : toute l'application Spring démarre, on appelle l'API HTTP. */
@SpringBootTest
@AutoConfigureMockMvc
class ItemApiIT {

    @Autowired
    private MockMvc mvc;

    @Test
    void healthRepondUp() throws Exception {
        mvc.perform(get("/actuator/health")).andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("UP"));
    }

    @Test
    void listeLesObjets() throws Exception {
        mvc.perform(get("/api/items")).andExpect(status().isOk())
                .andExpect(jsonPath("$.length()").value(3));
    }

    @Test
    void filtreParCategorie() throws Exception {
        mvc.perform(get("/api/items").param("category", "vinyles")).andExpect(status().isOk())
                .andExpect(jsonPath("$.length()").value(1))
                .andExpect(jsonPath("$[0].category").value("vinyles"));
    }

    @Test
    void objetAbsentDonne404() throws Exception {
        mvc.perform(get("/api/items/999")).andExpect(status().isNotFound());
    }

    @Test
    void renvoieUnObjet() throws Exception {
        mvc.perform(get("/api/items/2")).andExpect(status().isOk())
                .andExpect(jsonPath("$.title").value("Vinyle Abbey Road 1969"));
    }

    @Test
    void calculeLaCommission() throws Exception {
        mvc.perform(post("/api/sales/quote").contentType(MediaType.APPLICATION_JSON).content("{\"price\":200}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.commission").value(10.0))
                .andExpect(jsonPath("$.sellerAmount").value(190.0));
    }

    @Test
    void refuseUnPrixInvalide() throws Exception {
        mvc.perform(post("/api/sales/quote").contentType(MediaType.APPLICATION_JSON).content("{\"price\":-1}"))
                .andExpect(status().isBadRequest());
    }

    @Test
    void endpointsActuatorSensiblesNonExposes() throws Exception {
        mvc.perform(get("/actuator/env")).andExpect(status().isNotFound());
    }
}
