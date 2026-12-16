package shop.collector.api;

import java.math.BigDecimal;

/** Résultat du calcul : prix, commission Collector et part du vendeur. */
public record SaleQuote(BigDecimal price, BigDecimal commission, BigDecimal sellerAmount) {
}
