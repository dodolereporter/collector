package shop.collector.order;

import java.math.BigDecimal;
import java.time.Duration;
import java.util.Optional;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.http.client.SimpleClientHttpRequestFactory;
import org.springframework.stereotype.Component;
import org.springframework.web.client.HttpClientErrorException;
import org.springframework.web.client.RestClient;
import org.springframework.web.client.RestClientException;
import org.springframework.web.server.ResponseStatusException;

/** Appel direct (synchrone) au service catalog pour lire un article avant de le commander. */
@Component
public class CatalogClient {

    public record CatalogItem(long id, String title, BigDecimal price, String sellerId, String status) {
    }

    private final RestClient rest;

    @Autowired
    public CatalogClient(@Value("${collector.catalog-url}") String catalogUrl) {
        this(RestClient.builder().baseUrl(catalogUrl).requestFactory(timeouts()).build());
    }

    CatalogClient(RestClient rest) {
        this.rest = rest;
    }

    /** Délais courts : si le catalogue ne répond pas, on échoue vite au lieu de bloquer. */
    private static SimpleClientHttpRequestFactory timeouts() {
        SimpleClientHttpRequestFactory factory = new SimpleClientHttpRequestFactory();
        factory.setConnectTimeout(Duration.ofSeconds(2));
        factory.setReadTimeout(Duration.ofSeconds(5));
        return factory;
    }

    public Optional<CatalogItem> findItem(long id) {
        try {
            return Optional.ofNullable(rest.get().uri("/api/items/{id}", id).retrieve().body(CatalogItem.class));
        } catch (HttpClientErrorException.NotFound e) {
            return Optional.empty();
        } catch (RestClientException e) {
            throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE, "Catalogue indisponible", e);
        }
    }
}
