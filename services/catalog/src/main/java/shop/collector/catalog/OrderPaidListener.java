package shop.collector.catalog;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.amqp.rabbit.annotation.RabbitListener;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

/** Quand une commande est payée, l'article passe à "vendu" et sort du catalogue. */
@Component
public class OrderPaidListener {

    private static final Logger LOG = LoggerFactory.getLogger(OrderPaidListener.class);

    private final ItemRepository items;

    public OrderPaidListener(ItemRepository items) {
        this.items = items;
    }

    @RabbitListener(queues = Events.ORDER_PAID_QUEUE)
    @Transactional
    public void onOrderPaid(Events.OrderPaid event) {
        // Idempotent : recevoir deux fois le même message ne pose pas de problème.
        items.findById(event.itemId()).ifPresentOrElse(Item::markSold,
                () -> LOG.warn("Commande {} : article {} inconnu", event.orderId(), event.itemId()));
    }
}
