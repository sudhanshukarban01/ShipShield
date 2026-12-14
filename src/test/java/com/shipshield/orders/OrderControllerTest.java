package com.shipshield.orders;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;

import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;

import java.util.List;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class OrderControllerTest {

    @Mock
    private OrderService orderService;

    @InjectMocks
    private OrderController orderController;

    @Test
    void shouldCreateOrderSuccessfully() {

        CreateOrderRequest request =
                new CreateOrderRequest("MacBook Pro", 2);

        Order order = new Order(1L, "MacBook Pro", 2);

        when(orderService.create(request))
                .thenReturn(order);

        ResponseEntity<Order> response =
                orderController.create(request);

        assertEquals(HttpStatus.CREATED, response.getStatusCode());
        assertEquals(order, response.getBody());

        verify(orderService, times(1)).create(request);
    }

    @Test
    void shouldReturnAllOrders() {

        List<Order> orders = List.of(
                new Order(1L, "Keyboard", 1),
                new Order(2L, "Mouse", 2)
        );

        when(orderService.findAll())
                .thenReturn(orders);

        List<Order> result = orderController.list();

        assertEquals(2, result.size());
        assertEquals(orders, result);

        verify(orderService, times(1)).findAll();
    }

    @Test
    void shouldReturnOrderById() {

        Order order = new Order(1L, "Monitor", 1);

        when(orderService.findById(1L))
                .thenReturn(Optional.of(order));

        ResponseEntity<Order> response =
                orderController.get(1L);

        assertEquals(HttpStatus.OK, response.getStatusCode());
        assertEquals(order, response.getBody());

        verify(orderService, times(1)).findById(1L);
    }

    @Test
    void shouldReturnNotFoundWhenOrderDoesNotExist() {

        when(orderService.findById(999L))
                .thenReturn(Optional.empty());

        ResponseEntity<Order> response =
                orderController.get(999L);

        assertEquals(HttpStatus.NOT_FOUND, response.getStatusCode());
        assertNull(response.getBody());

        verify(orderService, times(1)).findById(999L);
    }
}