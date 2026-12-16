package shop.collector.catalog;

import java.util.List;
import org.springframework.data.jpa.repository.JpaRepository;

public interface ItemRepository extends JpaRepository<Item, Long> {

    List<Item> findByStatusOrderByIdDesc(Item.Status status);

    List<Item> findByStatusAndCategoryOrderByIdDesc(Item.Status status, String category);
}
