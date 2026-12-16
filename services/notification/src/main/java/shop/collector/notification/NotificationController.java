package shop.collector.notification;

import java.time.Instant;
import java.util.List;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/notifications")
public class NotificationController {

    public record NotificationView(long id, String message, Instant createdAt) {
    }

    private final NotificationRepository notifications;

    public NotificationController(NotificationRepository notifications) {
        this.notifications = notifications;
    }

    /** Mes notifications (les 50 plus récentes). Chaque utilisateur voit seulement les siennes. */
    @GetMapping
    public List<NotificationView> mine(@AuthenticationPrincipal Jwt jwt) {
        return notifications.findTop50ByUserIdOrderByIdDesc(jwt.getSubject()).stream()
                .map(n -> new NotificationView(n.getId(), n.getMessage(), n.getCreatedAt())).toList();
    }
}
