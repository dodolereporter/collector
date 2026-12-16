package shop.collector.order;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Positive;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.HttpStatus;
import org.springframework.http.ProblemDetail;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.server.ResponseStatusException;

@RestController
@RequestMapping("/api/orders")
public class OrderController {

    public record QuoteRequest(BigDecimal price) {
    }

    public record CreateOrderRequest(@NotNull @Positive Long itemId) {
    }

    public record OrderView(long id, long itemId, String itemTitle, BigDecimal price, BigDecimal commission,
            BigDecimal sellerAmount, String status, Instant createdAt) {
        static OrderView of(PurchaseOrder o) {
            return new OrderView(o.getId(), o.getItemId(), o.getItemTitle(), o.getPrice(), o.getCommission(),
                    o.getSellerAmount(), o.getStatus(), o.getCreatedAt());
        }
    }

    private final OrderRepository orders;
    private final CommissionService commissionService;
    private final CatalogClient catalog;
    private final PaymentGateway payments;
    private final Events.Publisher events;

    public OrderController(OrderRepository orders, CommissionService commissionService, CatalogClient catalog,
            PaymentGateway payments, Events.Publisher events) {
        this.orders = orders;
        this.commissionService = commissionService;
        this.catalog = catalog;
        this.payments = payments;
        this.events = events;
    }

    /** Calcul public de la commission (affiché avant l'achat). */
    @PostMapping("/quote")
    public CommissionService.SaleQuote quote(@RequestBody QuoteRequest request) {
        return commissionService.computeSale(request.price());
    }

    /** Achat d'un article : lecture du catalogue, paiement, enregistrement, puis événement "order.paid". */
    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public OrderView create(@Valid @RequestBody CreateOrderRequest request, @AuthenticationPrincipal Jwt jwt) {
        String buyerId = jwt.getSubject();
        CatalogClient.CatalogItem item = catalog.findItem(request.itemId())
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Article introuvable"));
        if (!"AVAILABLE".equals(item.status()) || orders.existsByItemId(item.id())) {
            throw new ResponseStatusException(HttpStatus.CONFLICT, "Article déjà vendu");
        }
        if (item.sellerId().equals(buyerId)) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Vous ne pouvez pas acheter votre propre article");
        }
        CommissionService.SaleQuote quote = commissionService.computeSale(item.price());
        String paymentRef = payments.charge(buyerId, quote.price());
        PurchaseOrder order;
        try {
            // La contrainte unique sur item_id bloque deux achats en même temps du même article.
            order = orders.saveAndFlush(new PurchaseOrder(item.id(), item.title(), buyerId, item.sellerId(), quote,
                    paymentRef));
        } catch (DataIntegrityViolationException e) {
            throw new ResponseStatusException(HttpStatus.CONFLICT, "Article déjà vendu");
        }
        events.orderPaid(order);
        return OrderView.of(order);
    }

    /** Mes achats. */
    @GetMapping
    public List<OrderView> mine(@AuthenticationPrincipal Jwt jwt) {
        return orders.findByBuyerIdOrderByIdDesc(jwt.getSubject()).stream().map(OrderView::of).toList();
    }

    @ExceptionHandler(IllegalArgumentException.class)
    public ProblemDetail badRequest(IllegalArgumentException e) {
        return ProblemDetail.forStatusAndDetail(HttpStatus.BAD_REQUEST, e.getMessage());
    }
}
