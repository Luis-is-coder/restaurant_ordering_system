document.addEventListener('DOMContentLoaded', function() {
    loadDashboardData();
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
        tableContainer.style.display = 'none';
        noOrders.style.display = 'block';
        return;
    }

    tableContainer.style.display = 'block';
    noOrders.style.display = 'none';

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

function formatDate(dateStr) {
    if (!dateStr) return '';
    return new Date(dateStr).toLocaleDateString('en-SG', {
        day: '2-digit', month: '2-digit', year: 'numeric'
    });
}
