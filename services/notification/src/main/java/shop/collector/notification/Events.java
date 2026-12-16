package shop.collector.notification;

import java.math.BigDecimal;
import java.util.List;
import org.springframework.amqp.core.Binding;
import org.springframework.amqp.core.BindingBuilder;
import org.springframework.amqp.core.Declarables;
import org.springframework.amqp.core.DirectExchange;
import org.springframework.amqp.core.Queue;
import org.springframework.amqp.core.QueueBuilder;
import org.springframework.amqp.core.TopicExchange;
import org.springframework.amqp.support.converter.JacksonJsonMessageConverter;
import org.springframework.amqp.support.converter.MessageConverter;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

/** Bus d'événements (RabbitMQ) : le service écoute les événements des autres services. */
@Configuration
public class Events {

    public static final String EXCHANGE = "collector.events";
    public static final String DEAD_LETTER_EXCHANGE = "collector.dead-letter";

    public static final String USER_REGISTERED_QUEUE = "notification.user-registered";
    public static final String ITEM_PUBLISHED_QUEUE = "notification.item-published";
    public static final String ORDER_PAID_QUEUE = "notification.order-paid";

    public record UserRegistered(String userId, String email, String displayName) {
    }

    public record ItemPublished(long itemId, String title, BigDecimal price, String sellerId) {
    }

    public record OrderPaid(long orderId, long itemId, String itemTitle, String buyerId, String sellerId,
            BigDecimal price, BigDecimal commission, BigDecimal sellerAmount) {
    }

    /** Échanges, files et liaisons. Chaque file a sa file "dead letter" (.dlq) pour les messages en erreur. */
    @Bean
    Declarables topology() {
        TopicExchange events = new TopicExchange(EXCHANGE, true, false);
        DirectExchange deadLetter = new DirectExchange(DEAD_LETTER_EXCHANGE, true, false);
        Declarables d = new Declarables(events, deadLetter);
        bind(d, events, deadLetter, USER_REGISTERED_QUEUE, "user.registered");
        bind(d, events, deadLetter, ITEM_PUBLISHED_QUEUE, "item.published");
        bind(d, events, deadLetter, ORDER_PAID_QUEUE, "order.paid");
        return d;
    }

    private static void bind(Declarables d, TopicExchange events, DirectExchange deadLetter, String queue,
            String routingKey) {
        Queue main = QueueBuilder.durable(queue)
                .deadLetterExchange(DEAD_LETTER_EXCHANGE).deadLetterRoutingKey(queue).build();
        Queue dlq = QueueBuilder.durable(queue + ".dlq").build();
        Binding mainBinding = BindingBuilder.bind(main).to(events).with(routingKey);
        Binding dlqBinding = BindingBuilder.bind(dlq).to(deadLetter).with(queue);
        d.getDeclarables().addAll(List.of(main, dlq, mainBinding, dlqBinding));
    }

    @Bean
    MessageConverter jsonMessageConverter() {
        return new JacksonJsonMessageConverter();
    }
}
