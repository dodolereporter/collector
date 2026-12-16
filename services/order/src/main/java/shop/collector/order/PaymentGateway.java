package shop.collector.order;

import java.math.BigDecimal;
import java.util.UUID;
import org.springframework.stereotype.Component;

/**
 * Adaptateur vers le prestataire de paiement externe.
 * Version de démo : le paiement est simulé et réussit toujours.
 * Les données de carte ne passent jamais par Collector (gérées par le prestataire).
 */
@Component
public class PaymentGateway {

    /** Retourne la référence du paiement chez le prestataire. */
    public String charge(String buyerId, BigDecimal amount) {
        return "SIMU-" + UUID.randomUUID();
    }
}
