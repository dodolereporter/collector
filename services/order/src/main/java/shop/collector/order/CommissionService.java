package shop.collector.order;

import java.math.BigDecimal;
import java.math.RoundingMode;
import org.springframework.stereotype.Service;

/** Règle métier Collector.shop : la plateforme prend 5 % sur chaque vente. */
@Service
public class CommissionService {

    public static final BigDecimal COMMISSION_RATE = new BigDecimal("0.05");

    /** Résultat du calcul : prix, commission Collector et part du vendeur. */
    public record SaleQuote(BigDecimal price, BigDecimal commission, BigDecimal sellerAmount) {
    }

    public SaleQuote computeSale(BigDecimal price) {
        if (price == null || price.signum() <= 0) {
            throw new IllegalArgumentException("Le prix doit être un nombre positif");
        }
        BigDecimal cleanPrice = price.setScale(2, RoundingMode.HALF_UP);
        BigDecimal commission = cleanPrice.multiply(COMMISSION_RATE).setScale(2, RoundingMode.HALF_UP);
        return new SaleQuote(cleanPrice, commission, cleanPrice.subtract(commission));
    }
}
