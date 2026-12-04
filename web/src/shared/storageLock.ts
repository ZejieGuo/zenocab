export async function withStorageLock<T>(key: string, update: () => T): Promise<T> {
  if (navigator.locks) return navigator.locks.request(key, update)
  return update()
}
