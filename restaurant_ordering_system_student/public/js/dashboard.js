document.addEventListener('DOMContentLoaded', function() {
    loadDashboardData();
    loadUnavailableProducts();
    setupFilterForm();
});

function loadDashboardData() {
    const urlParams = new URLSearchParams(window.location.search);

    fetch(`/dashboard/data?${urlParams.toString()}`)
        .then(response => response.json())
        .then(data => {
            if (data.success) {
                displayOrders(data.orders);
                populateCategories(data.categories);
                updateFilters(data.filters);
                updateUserWelcome(data.user);
            } else {
                console.error('Error loading dashboard data:', data.message);
            }
        })
        .catch(error => {
            console.error('Error:', error);
        });
}

function displayOrders(orders) {
    const tbody          = document.getElementById('orders-tbody');
    const noOrders       = document.getElementById('no-orders');
    const tableContainer = document.getElementById('orders-table-container');
    const title          = document.getElementById('order-summary-title');

    title.textContent = `Order Summary (${orders.length} orders)`;

    if (orders.length === 0) {
        tableContainer.classList.add('d-none');
        noOrders.classList.remove('d-none');
        return;
    }

    tableContainer.classList.remove('d-none');
    noOrders.classList.add('d-none');

    tbody.innerHTML = orders.map(order => `
        <tr>
            <td>#${order.order_id}</td>
            <td>${order.customer_name}</td>
            <td>${formatDate(order.order_date)}</td>
            <td>$${parseFloat(order.total_amount).toFixed(2)}</td>
            <td>
                <span class="badge bg-${getStatusBadgeClass(order.status)}">
                    ${order.status}
                </span>
            </td>
            <td>${order.product_count}</td>
            <td>${order.products_ordered}</td>
            <td>
                <div class="d-flex gap-1 align-items-center">
                    <select class="form-select form-select-sm" id="status-select-${order.order_id}" style="width:120px">
                        <option value="PACKING"   ${order.status === 'PACKING'   ? 'selected' : ''}>Packing</option>
                        <option value="COMPLETED" ${order.status === 'COMPLETED' ? 'selected' : ''}>Completed</option>
                        <option value="CANCELLED" ${order.status === 'CANCELLED' ? 'selected' : ''}>Cancelled</option>
                    </select>
                    <button class="btn btn-primary btn-sm" onclick="updateOrderStatus(${order.order_id})">Update</button>
                </div>
            </td>
        </tr>
    `).join('');
}

function getStatusBadgeClass(status) {
    switch (status) {
        case 'COMPLETED': return 'success';
        case 'CANCELLED': return 'danger';
        case 'PACKING':   return 'warning';
        default:          return 'secondary';
    }
}

function populateCategories(categories) {
    const categorySelect = document.getElementById('category');
    while (categorySelect.options.length > 1) categorySelect.remove(1);

    categories.forEach(category => {
        const option = document.createElement('option');
        option.value = category;
        option.textContent = category;
        categorySelect.appendChild(option);
    });
}

function updateFilters(filters) {
    if (filters.startDate)       document.getElementById('start_date').value = filters.startDate;
    if (filters.endDate)         document.getElementById('end_date').value   = filters.endDate;
    if (filters.productCategory) document.getElementById('category').value   = filters.productCategory;
    if (filters.sortBy)          document.getElementById('sort_by').value    = filters.sortBy;
    if (filters.sortOrder)       document.getElementById('sort_order').value = filters.sortOrder;
}

function setupFilterForm() {
    const form = document.getElementById('filter-form');
    form.addEventListener('submit', function(e) {
        e.preventDefault();

        const params = new URLSearchParams();
        for (const [key, value] of new FormData(form).entries()) {
            if (value.trim() !== '') params.append(key, value);
        }

        window.history.pushState({}, '', `${window.location.pathname}?${params.toString()}`);
        loadDashboardData();
    });
}

function clearFilters() {
    document.getElementById('start_date').value  = '';
    document.getElementById('end_date').value    = '';
    document.getElementById('category').value    = '';
    document.getElementById('sort_by').value     = 'order_date';
    document.getElementById('sort_order').value  = 'DESC';

    window.history.pushState({}, '', window.location.pathname);
    loadDashboardData();
}

function updateUserWelcome(user) {
    const el = document.getElementById('user-welcome');
    if (el && user) el.textContent = `Welcome, ${user.name}`;
}

window.addEventListener('popstate', loadDashboardData);

let _pendingCancelOrderId = null;

function updateOrderStatus(orderId) {
    const select = document.getElementById(`status-select-${orderId}`);
    const status = select.value;
    if (status === 'CANCELLED') {
        showCancelReasonModal(orderId);
        return;
    }
    performUpdateOrderStatus(orderId, status, null);
}

function showCancelReasonModal(orderId) {
    _pendingCancelOrderId = orderId;
    document.getElementById('reason-out-of-stock').checked = true;
    document.getElementById('reason-other').checked = false;
    document.getElementById('other-reason-group').classList.add('d-none');
    document.getElementById('cancel-reason-text').value = '';
    document.getElementById('cancel-reason-msg').innerHTML = '';
    bootstrap.Modal.getOrCreateInstance(document.getElementById('cancelReasonModal')).show();
}

function toggleOtherReason() {
    const selected = document.querySelector('input[name="cancelReason"]:checked');
    const isOther  = selected && selected.value !== 'Out of Stock';
    document.getElementById('other-reason-group').classList.toggle('d-none', !isOther);
}

async function confirmCancelOrder() {
    const selectedRadio = document.querySelector('input[name="cancelReason"]:checked');
    let reason;

    if (!selectedRadio || selectedRadio.value === 'Out of Stock') {
        reason = 'Out of Stock';
    } else {
        reason = document.getElementById('cancel-reason-text').value.trim();
        if (!reason) {
            document.getElementById('cancel-reason-msg').innerHTML =
                '<div class="alert alert-warning py-1">Please enter a cancellation reason.</div>';
            return;
        }
    }

    bootstrap.Modal.getOrCreateInstance(document.getElementById('cancelReasonModal')).hide();
    await performUpdateOrderStatus(_pendingCancelOrderId, 'CANCELLED', reason);
    _pendingCancelOrderId = null;
}

async function performUpdateOrderStatus(orderId, status, reason) {
    try {
        const res  = await fetch(`/orders/${orderId}/status`, {
            method: 'PUT',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({ status, reason })
        });
        const data = await res.json();
        if (data.success) {
            loadDashboardData();
            loadUnavailableProducts();
        } else {
            alert(data.message);
        }
    } catch (e) {
        alert('Failed to update order status.');
    }
}

async function loadUnavailableProducts() {
    try {
        const res  = await fetch('/products');
        const data = await res.json();
        const tbody     = document.getElementById('product-availability-tbody');
        const noMsg     = document.getElementById('no-products-msg');
        const container = document.getElementById('product-availability-container');

        if (!data.success || data.products.length === 0) {
            noMsg.classList.remove('d-none');
            container.classList.add('d-none');
            return;
        }
        noMsg.classList.add('d-none');
        container.classList.remove('d-none');
        tbody.innerHTML = data.products.map(p => `
            <tr>
                <td>${p.name}</td>
                <td>${p.category || '—'}</td>
                <td>$${parseFloat(p.price).toFixed(2)}</td>
                <td>
                    <span class="badge bg-${p.is_available ? 'success' : 'secondary'}">
                        ${p.is_available ? 'Available' : 'Unavailable'}
                    </span>
                </td>
                <td>
                    ${p.is_available
                        ? `<button class="btn btn-outline-danger btn-sm"
                                   onclick="setProductAvailability(${p.product_id}, false)">
                               Mark Unavailable
                           </button>`
                        : `<button class="btn btn-success btn-sm"
                                   onclick="setProductAvailability(${p.product_id}, true)">
                               Mark Available
                           </button>`
                    }
                </td>
            </tr>
        `).join('');
    } catch (e) {
        console.error('Error loading products:', e);
    }
}

async function setProductAvailability(productId, isAvailable) {
    try {
        const res  = await fetch(`/dashboard/products/${productId}/availability`, {
            method: 'PUT',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({ is_available: isAvailable })
        });
        const data = await res.json();
        if (data.success) {
            loadUnavailableProducts();
        } else {
            alert(data.message);
        }
    } catch (e) {
        alert('Failed to update product availability.');
    }
}

function formatDate(dateStr) {
    if (!dateStr) return '';
    return new Date(dateStr).toLocaleDateString('en-SG', {
        day: '2-digit', month: '2-digit', year: 'numeric'
    });
}
