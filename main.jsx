import React from 'react'
import { createRoot } from 'react-dom/client'
import App from './App.jsx'
import './ui/theme.css'
import './ui/app.css'
import './ui/responsive.css'

createRoot(document.getElementById('root')).render(<React.StrictMode><App /></React.StrictMode>)
