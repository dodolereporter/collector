package shop.collector.notification;

import java.math.BigDecimal;
import java.text.NumberFormat;
import java.util.Locale;
import org.springframework.amqp.rabbit.annotation.RabbitListener;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

/** Transforme les événements du bus en notifications pour les utilisateurs. */
@Component
public class EventListeners {

    private final NotificationRepository notifications;

    public EventListeners(NotificationRepository notifications) {
        this.notifications = notifications;
    }

    @RabbitListener(queues = Events.USER_REGISTERED_QUEUE)
    public void onUserRegistered(Events.UserRegistered e) {
        notify(e.userId(), "Bienvenue sur Collector.shop, " + e.displayName() + " !");
    }

    @RabbitListener(queues = Events.ITEM_PUBLISHED_QUEUE)
    public void onItemPublished(Events.ItemPublished e) {
        notify(e.sellerId(), "Votre article « " + e.title() + " » est en ligne au prix de " + euros(e.price()) + ".");
    }

    @RabbitListener(queues = Events.ORDER_PAID_QUEUE)
    @Transactional
    public void onOrderPaid(Events.OrderPaid e) {
        notify(e.buyerId(), "Commande confirmée : « " + e.itemTitle() + " » pour " + euros(e.price()) + ".");
        notify(e.sellerId(), "Votre article « " + e.itemTitle() + " » est vendu. Vous recevrez "
                + euros(e.sellerAmount()) + " (commission Collector : " + euros(e.commission()) + ").");
    }

    private void notify(String userId, String message) {
        notifications.save(new Notification(userId, message));
    }

    static String euros(BigDecimal amount) {
        // Espaces insécables remplacées par des espaces simples (affichage plus simple partout).
        return NumberFormat.getCurrencyInstance(Locale.FRANCE).format(amount).replace(' ', ' ').replace(' ', ' ');
    }
}
