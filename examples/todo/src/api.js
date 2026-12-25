async function send(path = '', options = {}) {
  const response = await fetch(`/api/todos${path}`, {
    ...options,
    headers: { 'Content-Type': 'application/json' },
  })
  if (response.status === 204) return null

  const body = await response.json().catch(() => null)
  if (!response.ok || body === null) {
    throw new Error(body?.error ?? 'The server could not answer. Is it running?')
  }
  return body
}

export const listTodos = () => send()

export const addTodo = (title) =>
  send('', { method: 'POST', body: JSON.stringify({ title }) })

export const setDone = (id, done) =>
  send(`/${id}`, { method: 'PATCH', body: JSON.stringify({ done }) })

export const deleteTodo = (id) => send(`/${id}`, { method: 'DELETE' })
