package com.shipshield.orders;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

import java.util.List;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.*;

class OrderServiceTest {

    private OrderService orderService;

    @BeforeEach
    void setUp() {
        orderService = new OrderService();
    }

    @Test
    void shouldCreateOrderSuccessfully() {

        CreateOrderRequest request =
                new CreateOrderRequest("MacBook Pro", 2);

        Order order = orderService.create(request);

        assertNotNull(order);
        assertEquals(1L, order.id());
        assertEquals("MacBook Pro", order.productName());
        assertEquals(2, order.quantity());
    }

    @Test
    void shouldReturnAllOrders() {

        orderService.create(
                new CreateOrderRequest("Keyboard", 1)
        );

        orderService.create(
                new CreateOrderRequest("Mouse", 2)
        );

        List<Order> orders = orderService.findAll();

        assertEquals(2, orders.size());
        assertEquals("Keyboard", orders.get(0).productName());
        assertEquals("Mouse", orders.get(1).productName());
    }

    @Test
    void shouldReturnOrderById() {

        Order createdOrder = orderService.create(
                new CreateOrderRequest("Monitor", 1)
        );

        Optional<Order> result =
                orderService.findById(createdOrder.id());

        assertTrue(result.isPresent());
        assertEquals(createdOrder, result.get());
    }

    @Test
    void shouldReturnEmptyWhenOrderDoesNotExist() {

        Optional<Order> result =
                orderService.findById(999L);

        assertTrue(result.isEmpty());
    }

    @Test
    void shouldReturnEmptyListWhenNoOrdersExist() {

        List<Order> orders = orderService.findAll();

        assertTrue(orders.isEmpty());
    }
}