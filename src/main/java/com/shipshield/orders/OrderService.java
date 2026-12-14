package com.shipshield.orders;

import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.concurrent.ConcurrentSkipListMap;
import java.util.concurrent.atomic.AtomicLong;

import org.springframework.stereotype.Service;

@Service
public class OrderService {
    private final Map<Long, Order> orders = new ConcurrentSkipListMap<>();
    private final AtomicLong nextId = new AtomicLong(1);

    public Order create(CreateOrderRequest request) {
        Order order = new Order(nextId.getAndIncrement(), request.productName().strip(), request.quantity());
        orders.put(order.id(), order);
        return order;
    }

    public List<Order> findAll() {
        return List.copyOf(orders.values());
    }

    public Optional<Order> findById(long id) {
        return Optional.ofNullable(orders.get(id));
    }
}
