package shop.collector.order;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import java.math.BigDecimal;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.NullSource;
import org.junit.jupiter.params.provider.ValueSource;

/** Tests unitaires : règle de commission de 5 %. */
class CommissionServiceTest {

    private final CommissionService service = new CommissionService();

    @Test
    void leTauxEstDeCinqPourcent() {
        assertThat(CommissionService.COMMISSION_RATE).isEqualByComparingTo("0.05");
    }

    @Test
    void calculeCommissionEtPartVendeur() {
        CommissionService.SaleQuote q = service.computeSale(new BigDecimal("100"));
        assertThat(q.commission()).isEqualByComparingTo("5.00");
        assertThat(q.sellerAmount()).isEqualByComparingTo("95.00");
    }

    @Test
    void arrondiAuCentime() {
        CommissionService.SaleQuote q = service.computeSale(new BigDecimal("89.90"));
        assertThat(q.commission()).isEqualByComparingTo("4.50");
        assertThat(q.sellerAmount()).isEqualByComparingTo("85.40");
    }

    @ParameterizedTest
    @NullSource
    @ValueSource(strings = {"0", "-10"})
    void refusePrixInvalide(BigDecimal price) {
        assertThatThrownBy(() -> service.computeSale(price)).isInstanceOf(IllegalArgumentException.class);
    }
}
