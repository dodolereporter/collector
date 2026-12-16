package shop.collector.api;

import java.math.BigDecimal;

/** Objet de collection mis en vente. */
public record Item(long id, String title, String category, BigDecimal price) {
}
