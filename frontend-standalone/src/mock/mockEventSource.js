// Mock EventSource to emulate real-time Server-Sent Events without any backend server.
class MockEventSource extends EventTarget {
  constructor(url) {
    super();
    this.url = url;
    this.readyState = 1; // 1 = OPEN

    this._listeners = new Map();

    this._productHandler = (e) => {
      this._emit('product_updated', e.detail);
      this._emit('product_created', e.detail);
    };
    this._orderHandler = (e) => {
      this._emit('order_updated', e.detail);
    };
    this._categoryHandler = (e) => {
      this._emit('category_updated', e.detail);
    };
    this._shippingHandler = (e) => {
      this._emit('shipping_updated', e.detail);
    };

    window.addEventListener('system:product_updated', this._productHandler);
    window.addEventListener('system:order_updated', this._orderHandler);
    window.addEventListener('system:category_updated', this._categoryHandler);
    window.addEventListener('system:shipping_updated', this._shippingHandler);

    // Trigger onopen asynchronously
    setTimeout(() => {
      if (typeof this.onopen === 'function') {
        this.onopen(new Event('open'));
      }
    }, 50);
  }

  _emit(eventName, data) {
    const event = new MessageEvent(eventName, {
      data: JSON.stringify(data)
    });
    this.dispatchEvent(event);
  }

  close() {
    this.readyState = 2; // 2 = CLOSED
    window.removeEventListener('system:product_updated', this._productHandler);
    window.removeEventListener('system:order_updated', this._orderHandler);
    window.removeEventListener('system:category_updated', this._categoryHandler);
    window.removeEventListener('system:shipping_updated', this._shippingHandler);
  }
}

if (typeof window !== 'undefined') {
  window.EventSource = MockEventSource;
}

export default MockEventSource;
