(() => {
  const endpoint = "https://czxllunrwuybzgolqxiv.supabase.co/functions/v1/web-push";
  async function request(token, payload) {
    const res = await fetch(endpoint, {
      method: "POST",
      headers: { Authorization: "Bearer " + token, "Content-Type": "application/json" },
      body: JSON.stringify(payload)
    });
    const data = await res.json();
    if (!res.ok) throw new Error(data.error || "push недоступен");
    return data;
  }

  window.enableMolPush = async token => {
    if (!("serviceWorker" in navigator) || !("PushManager" in window) || !("Notification" in window)) {
      throw new Error("браузер не поддерживает push");
    }
    if (await Notification.requestPermission() !== "granted") {
      throw new Error("уведомления не разрешены");
    }
    const { publicKey } = await request(token, { action: "key" });
    const registration = await navigator.serviceWorker.register("/push-sw.js");
    await navigator.serviceWorker.ready;
    const encoded = publicKey.replace(/-/g, "+").replace(/_/g, "/");
    const key = Uint8Array.from(atob(encoded.padEnd(Math.ceil(encoded.length / 4) * 4, "=")), ch => ch.charCodeAt(0));
    let subscription = await registration.pushManager.getSubscription();
    if (subscription) {
      const existing = new Uint8Array(subscription.options.applicationServerKey || []);
      if (existing.length !== key.length || existing.some((byte, i) => byte !== key[i])) {
        await subscription.unsubscribe();
        subscription = null;
      }
    }
    if (!subscription) await registration.pushManager.subscribe({ userVisibleOnly: true, applicationServerKey: key });
    return "push подключён";
  };

  window.testMolPush = async token => {
    const registration = await navigator.serviceWorker.getRegistration("/");
    const subscription = await registration?.pushManager.getSubscription();
    if (!subscription) throw new Error("сначала подключите push");
    await request(token, { action: "test", subscription: subscription.toJSON() });
    return "тестовое уведомление отправлено";
  };
})();
