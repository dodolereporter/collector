package shop.collector.order;

import java.math.BigDecimal;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.amqp.AmqpException;
import org.springframework.amqp.core.TopicExchange;
import org.springframework.amqp.rabbit.core.RabbitTemplate;
import org.springframework.amqp.support.converter.JacksonJsonMessageConverter;
import org.springframework.amqp.support.converter.MessageConverter;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.stereotype.Component;

/** Bus d'événements (RabbitMQ) : le service commandes publie "order.paid". */
@Configuration
public class Events {

    public static final String EXCHANGE = "collector.events";

    public record OrderPaid(long orderId, long itemId, String itemTitle, String buyerId, String sellerId,
            BigDecimal price, BigDecimal commission, BigDecimal sellerAmount) {
    }

    @Bean
    TopicExchange eventsExchange() {
        return new TopicExchange(EXCHANGE, true, false);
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

        public void orderPaid(PurchaseOrder o) {
            try {
                rabbit.convertAndSend(EXCHANGE, "order.paid", new OrderPaid(o.getId(), o.getItemId(), o.getItemTitle(),
                        o.getBuyerId(), o.getSellerId(), o.getPrice(), o.getCommission(), o.getSellerAmount()));
            } catch (AmqpException e) {
                // Amélioration possible : pattern "outbox" pour ne perdre aucun événement.
                LOG.warn("Événement order.paid non publié (commande {}) : {}", o.getId(), e.getMessage());
            }
        }
    }
}
