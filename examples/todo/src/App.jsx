import { useEffect, useState } from 'react'
import { addTodo, deleteTodo, listTodos, setDone } from './api.js'

export function App() {
  const [todos, setTodos] = useState(null)
  const [title, setTitle] = useState('')
  const [error, setError] = useState('')

  async function run(change) {
    try {
      await change()
      setTodos(await listTodos())
      setError('')
    } catch (problem) {
      setError(problem.message)
    }
  }

  useEffect(() => {
    run(async () => {})
  }, [])

  function handleSubmit(event) {
    event.preventDefault()
    run(async () => {
      await addTodo(title)
      setTitle('')
    })
  }

  return (
    <main>
      <h1>Todo</h1>

      <form onSubmit={handleSubmit}>
        <input
          aria-label="New todo"
          placeholder="What needs doing?"
          maxLength={200}
          value={title}
          onChange={(event) => setTitle(event.target.value)}
        />
        <button disabled={title.trim() === ''}>Add</button>
      </form>

      {error && <p role="alert">{error}</p>}
      {todos && <TodoList todos={todos} run={run} />}
    </main>
  )
}

function TodoList({ todos, run }) {
  if (todos.length === 0) return <p className="note">Nothing to do yet.</p>

  const left = todos.filter((todo) => !todo.done).length
  return (
    <>
      <ul>
        {todos.map((todo) => (
          <TodoItem key={todo.id} todo={todo} run={run} />
        ))}
      </ul>
      <p className="note">{left === 0 ? 'All done.' : `${left} left`}</p>
    </>
  )
}

function TodoItem({ todo, run }) {
  return (
    <li>
      <label>
        <input
          type="checkbox"
          checked={todo.done}
          onChange={() => run(() => setDone(todo.id, !todo.done))}
        />
        <span className={todo.done ? 'done' : ''}>{todo.title}</span>
      </label>
      <button
        className="delete"
        aria-label={`Delete ${todo.title}`}
        onClick={() => run(() => deleteTodo(todo.id))}
      >
        Delete
      </button>
    </li>
  )
}
