export default function ping() {
  return { serverTime: new Date().toISOString() };
}
