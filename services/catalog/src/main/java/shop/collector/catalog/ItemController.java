package shop.collector.catalog;

import jakarta.validation.Valid;
import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Digits;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;
import java.util.List;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.server.ResponseStatusException;

@RestController
@RequestMapping("/api/items")
public class ItemController {

    public record ItemView(long id, String title, String description, String category, BigDecimal price,
            String sellerId, String sellerName, String status) {
        static ItemView of(Item i) {
            return new ItemView(i.getId(), i.getTitle(), i.getDescription(), i.getCategory(), i.getPrice(),
                    i.getSellerId(), i.getSellerName(), i.getStatus().name());
        }
    }

    public record CreateItemRequest(
            @NotBlank @Size(max = 120) String title,
            @Size(max = 2000) String description,
            @NotBlank @Pattern(regexp = "[a-z-]{2,30}", message = "catégorie : lettres minuscules et tirets") String category,
            @NotNull @DecimalMin("0.01") @DecimalMax("1000000") @Digits(integer = 7, fraction = 2) BigDecimal price) {
    }

    private final ItemRepository items;
    private final Events.Publisher events;

    public ItemController(ItemRepository items, Events.Publisher events) {
        this.items = items;
        this.events = events;
    }

    /** Catalogue public : seulement les articles encore en vente. */
    @GetMapping
    public List<ItemView> list(@RequestParam(required = false) String category) {
        List<Item> result = category == null
                ? items.findByStatusOrderByIdDesc(Item.Status.AVAILABLE)
                : items.findByStatusAndCategoryOrderByIdDesc(Item.Status.AVAILABLE, category);
        return result.stream().map(ItemView::of).toList();
    }

    @GetMapping("/{id}")
    public ItemView get(@PathVariable long id) {
        return ItemView.of(find(id));
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    @Transactional
    public ItemView create(@Valid @RequestBody CreateItemRequest request, @AuthenticationPrincipal Jwt jwt) {
        String sellerName = jwt.getClaimAsString("name");
        Item item = items.save(new Item(request.title().trim(), request.description(), request.category(),
                request.price(), jwt.getSubject(), sellerName != null ? sellerName : "Vendeur"));
        events.itemPublished(item);
        return ItemView.of(item);
    }

    /** Le vendeur retire son article. Un administrateur peut retirer n'importe quel article (modération). */
    @DeleteMapping("/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Transactional
    public void delete(@PathVariable long id, Authentication auth) {
        Item item = find(id);
        boolean admin = auth.getAuthorities().stream().anyMatch(a -> "ROLE_ADMIN".equals(a.getAuthority()));
        if (!admin && !item.getSellerId().equals(auth.getName())) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Seul le vendeur peut retirer cet article");
        }
        if (item.getStatus() == Item.Status.SOLD) {
            throw new ResponseStatusException(HttpStatus.CONFLICT, "Article déjà vendu");
        }
        items.delete(item);
    }

    private Item find(long id) {
        return items.findById(id)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Article introuvable"));
    }
}
