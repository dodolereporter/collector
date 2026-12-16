package shop.collector.catalog;

import java.math.BigDecimal;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.amqp.AmqpException;
import org.springframework.amqp.core.Binding;
import org.springframework.amqp.core.BindingBuilder;
import org.springframework.amqp.core.DirectExchange;
import org.springframework.amqp.core.Queue;
import org.springframework.amqp.core.QueueBuilder;
import org.springframework.amqp.core.TopicExchange;
import org.springframework.amqp.rabbit.core.RabbitTemplate;
import org.springframework.amqp.support.converter.JacksonJsonMessageConverter;
import org.springframework.amqp.support.converter.MessageConverter;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.stereotype.Component;

/** Bus d'événements (RabbitMQ) : ce que le catalogue publie et ce qu'il écoute. */
@Configuration
public class Events {

    public static final String EXCHANGE = "collector.events";
    public static final String DEAD_LETTER_EXCHANGE = "collector.dead-letter";
    public static final String ORDER_PAID_QUEUE = "catalog.order-paid";

    /** Publié : un article est en ligne. */
    public record ItemPublished(long itemId, String title, BigDecimal price, String sellerId) {
    }

    /** Écouté : une commande est payée (l'article devient "vendu"). */
    public record OrderPaid(long orderId, long itemId, String itemTitle, String buyerId, String sellerId,
            BigDecimal price, BigDecimal commission, BigDecimal sellerAmount) {
    }

    @Bean
    TopicExchange eventsExchange() {
        return new TopicExchange(EXCHANGE, true, false);
    }

    @Bean
    DirectExchange deadLetterExchange() {
        return new DirectExchange(DEAD_LETTER_EXCHANGE, true, false);
    }

    @Bean
    Queue orderPaidQueue() {
        return QueueBuilder.durable(ORDER_PAID_QUEUE)
                .deadLetterExchange(DEAD_LETTER_EXCHANGE).deadLetterRoutingKey(ORDER_PAID_QUEUE).build();
    }

    @Bean
    Binding orderPaidBinding() {
        return BindingBuilder.bind(orderPaidQueue()).to(eventsExchange()).with("order.paid");
    }

    @Bean
    Queue orderPaidDeadLetterQueue() {
        return QueueBuilder.durable(ORDER_PAID_QUEUE + ".dlq").build();
    }

    @Bean
    Binding orderPaidDeadLetterBinding() {
        return BindingBuilder.bind(orderPaidDeadLetterQueue()).to(deadLetterExchange()).with(ORDER_PAID_QUEUE);
    }

    @Bean
    MessageConverter jsonMessageConverter() {
        return new JacksonJsonMessageConverter();
    }

    @Component
    public static class Publisher {

        private static final Logger LOG = LoggerFactory.getLogger(Publisher.class);

        private final RabbitTemplate rabbit;

        public Publisher(RabbitTemplate rabbit) {
            this.rabbit = rabbit;
        }

        public void itemPublished(Item item) {
            try {
                rabbit.convertAndSend(EXCHANGE, "item.published",
                        new ItemPublished(item.getId(), item.getTitle(), item.getPrice(), item.getSellerId()));
            } catch (AmqpException e) {
                // Le bus est en panne : l'article est quand même en ligne.
                LOG.warn("Événement item.published non publié : {}", e.getMessage());
            }
        }
    }
}
