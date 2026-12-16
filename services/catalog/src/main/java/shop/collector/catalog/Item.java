package shop.collector.catalog;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.math.BigDecimal;
import java.time.Instant;

/** Objet de collection mis en vente. */
@Entity
@Table(name = "items")
public class Item {

    public enum Status { AVAILABLE, SOLD }

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(nullable = false)
    private String title;

    private String description;

    @Column(nullable = false)
    private String category;

    @Column(nullable = false, precision = 12, scale = 2)
    private BigDecimal price;

    /** Identifiant du vendeur (claim "sub" du jeton JWT). */
    @Column(name = "seller_id", nullable = false)
    private String sellerId;

    @Column(name = "seller_name", nullable = false)
    private String sellerName;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    private Status status;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    protected Item() {
        // pour JPA
    }

    public Item(String title, String description, String category, BigDecimal price, String sellerId,
            String sellerName) {
        this.title = title;
        this.description = description;
        this.category = category;
        this.price = price;
        this.sellerId = sellerId;
        this.sellerName = sellerName;
        this.status = Status.AVAILABLE;
        this.createdAt = Instant.now();
    }

    public void markSold() {
        this.status = Status.SOLD;
    }

    public Long getId() {
        return id;
    }

    public String getTitle() {
        return title;
    }

    public String getDescription() {
        return description;
    }

    public String getCategory() {
        return category;
    }

    public BigDecimal getPrice() {
        return price;
    }

    public String getSellerId() {
        return sellerId;
    }

    public String getSellerName() {
        return sellerName;
    }

    public Status getStatus() {
        return status;
    }
}
