import express from 'express'
import { addTodo, createTable, deleteTodo, listTodos, setDone } from './database.js'

const host = process.env.HOST ?? '127.0.0.1'
const port = Number(process.env.PORT ?? 4000)
const app = express()

app.use(express.json())
app.use(express.static('dist'))

app.param('id', (request, response, next, id) => {
  if (/^\d{1,9}$/.test(id)) {
    next()
  } else {
    response.status(404).json({ error: 'There is no such todo' })
  }
})

app.get('/api/todos', async (request, response) => {
  response.json(await listTodos())
})

app.post('/api/todos', async (request, response) => {
  const title = String(request.body?.title ?? '').trim()
  if (title === '' || title.length > 200) {
    response.status(400).json({ error: 'A todo needs a title of 1 to 200 characters' })
    return
  }
  response.status(201).json(await addTodo(title))
})

app.patch('/api/todos/:id', async (request, response) => {
  const done = request.body?.done
  if (typeof done !== 'boolean') {
    response.status(400).json({ error: '"done" must be true or false' })
    return
  }

  const todo = await setDone(request.params.id, done)
  if (todo) {
    response.json(todo)
  } else {
    response.status(404).json({ error: 'There is no such todo' })
  }
})

app.delete('/api/todos/:id', async (request, response) => {
  if (await deleteTodo(request.params.id)) {
    response.status(204).end()
  } else {
    response.status(404).json({ error: 'There is no such todo' })
  }
})

await createTable()
app.listen(port, host, (error) => {
  if (error) throw error
  console.log(`Listening on http://${host}:${port}`)
})
