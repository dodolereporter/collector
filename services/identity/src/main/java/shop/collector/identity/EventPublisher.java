package shop.collector.identity;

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

/** Publie les événements du service sur le bus RabbitMQ (échange "collector.events"). */
@Component
public class EventPublisher {

    public static final String EXCHANGE = "collector.events";

    /** Événement : un compte vient d'être créé. */
    public record UserRegistered(String userId, String email, String displayName) {
    }

    private static final Logger LOG = LoggerFactory.getLogger(EventPublisher.class);

    private final RabbitTemplate rabbit;

    public EventPublisher(RabbitTemplate rabbit) {
        this.rabbit = rabbit;
    }

    public void userRegistered(UserAccount user) {
        send("user.registered", new UserRegistered(String.valueOf(user.getId()), user.getEmail(), user.getDisplayName()));
    }

    private void send(String routingKey, Object event) {
        try {
            rabbit.convertAndSend(EXCHANGE, routingKey, event);
        } catch (AmqpException e) {
            // Le bus est en panne : l'action de l'utilisateur réussit quand même.
            // Amélioration possible : pattern "outbox" pour ne perdre aucun événement.
            LOG.warn("Événement {} non publié : {}", routingKey, e.getMessage());
        }
    }

    @Configuration
    static class RabbitConfig {

        @Bean
        TopicExchange eventsExchange() {
            return new TopicExchange(EXCHANGE, true, false);
        }

        @Bean
        MessageConverter jsonMessageConverter() {
            return new JacksonJsonMessageConverter();
        }
    }
}
