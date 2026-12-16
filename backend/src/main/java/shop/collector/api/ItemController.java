package shop.collector.api;

import java.math.BigDecimal;
import java.util.List;
import java.util.Map;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api")
public class ItemController {

    // Données fictives en mémoire (pas de base de données pour la démo).
    private static final List<Item> ITEMS = List.of(
            new Item(1, "Carte Pokémon Dracaufeu 1re édition", "cartes", new BigDecimal("1200.00")),
            new Item(2, "Vinyle Abbey Road 1969", "vinyles", new BigDecimal("350.00")),
            new Item(3, "Figurine Star Wars 1978", "figurines", new BigDecimal("89.90")));

    private final CommissionService commissionService;

    public ItemController(CommissionService commissionService) {
        this.commissionService = commissionService;
    }

    @GetMapping("/items")
    public List<Item> list(@RequestParam(required = false) String category) {
        if (category == null) {
            return ITEMS;
        }
        return ITEMS.stream().filter(i -> i.category().equals(category)).toList();
    }

    @GetMapping("/items/{id}")
    public ResponseEntity<Item> get(@PathVariable long id) {
        return ITEMS.stream().filter(i -> i.id() == id).findFirst()
                .map(ResponseEntity::ok)
                .orElse(ResponseEntity.notFound().build());
    }

    public record QuoteRequest(BigDecimal price) {
    }

    @PostMapping("/sales/quote")
    public SaleQuote quote(@RequestBody QuoteRequest request) {
        return commissionService.computeSale(request.price());
    }

    @ExceptionHandler(IllegalArgumentException.class)
    public ResponseEntity<Map<String, String>> badRequest(IllegalArgumentException e) {
        return ResponseEntity.status(HttpStatus.BAD_REQUEST).body(Map.of("error", e.getMessage()));
    }
}
