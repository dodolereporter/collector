package shop.collector.order;

import java.util.List;
import org.springframework.data.jpa.repository.JpaRepository;

public interface OrderRepository extends JpaRepository<PurchaseOrder, Long> {

    List<PurchaseOrder> findByBuyerIdOrderByIdDesc(String buyerId);

    boolean existsByItemId(Long itemId);
}
