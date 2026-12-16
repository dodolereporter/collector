package shop.collector.order;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.springframework.test.web.client.match.MockRestRequestMatchers.requestTo;
import static org.springframework.test.web.client.response.MockRestResponseCreators.withResourceNotFound;
import static org.springframework.test.web.client.response.MockRestResponseCreators.withServerError;
import static org.springframework.test.web.client.response.MockRestResponseCreators.withSuccess;

import org.junit.jupiter.api.Test;
import org.springframework.http.MediaType;
import org.springframework.test.web.client.MockRestServiceServer;
import org.springframework.web.client.RestClient;
import org.springframework.web.server.ResponseStatusException;

/** Tests unitaires du client HTTP vers le catalogue (serveur simulé). */
class CatalogClientTest {

    private final RestClient.Builder builder = RestClient.builder().baseUrl("http://catalog");
    private final MockRestServiceServer server = MockRestServiceServer.bindTo(builder).build();
    private final CatalogClient client = new CatalogClient(builder.build());

    @Test
    void litUnArticle() {
        server.expect(requestTo("http://catalog/api/items/7")).andRespond(withSuccess(
                "{\"id\":7,\"title\":\"Vinyle\",\"price\":350.00,\"sellerId\":\"demo\",\"status\":\"AVAILABLE\"}",
                MediaType.APPLICATION_JSON));
        assertThat(client.findItem(7)).get().extracting(CatalogClient.CatalogItem::title).isEqualTo("Vinyle");
    }

    @Test
    void articleAbsent() {
        server.expect(requestTo("http://catalog/api/items/8")).andRespond(withResourceNotFound());
        assertThat(client.findItem(8)).isEmpty();
    }

    @Test
    void catalogueEnErreur() {
        server.expect(requestTo("http://catalog/api/items/9")).andRespond(withServerError());
        assertThatThrownBy(() -> client.findItem(9)).isInstanceOf(ResponseStatusException.class);
    }
}
