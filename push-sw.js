self.addEventListener("push", event => {
  const text = event.data?.text();
  let data;
  try {
    data = text ? JSON.parse(text) : {};
  } catch {
    data = { body: text };
  }
  const title = typeof data?.title === "string" && data.title ? data.title : "Mol";
  const body = typeof data?.body === "string" && data.body ? data.body : "новое уведомление";
  event.waitUntil(self.registration.showNotification(title, {
    body,
    data: { url: "/" }
  }));
});

self.addEventListener("notificationclick", event => {
  event.notification.close();
  event.waitUntil(clients.openWindow("/"));
});
