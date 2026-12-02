package main

import (
	"log/slog"
	"os"
	"strings"
	"time"

	"github.com/gin-gonic/gin"
)

// Logs en JSON, una línea por evento, con los mismos campos en los 6 servicios de Tero:
// time, level (info, warn o error), service y msg. Las líneas de los pedidos HTTP
// agregan method, path, status y duration_ms. Así una sola consulta de CloudWatch
// Logs Insights busca en todos los servicios a la vez.

const nombreServicio = "catalog"

// configurarLogs deja slog en JSON como logger por defecto. slog.SetDefault también
// redirige el paquete log de la biblioteca estándar, así que log.Println y log.Fatal
// salen en el mismo formato.
func configurarLogs() {
	handler := slog.NewJSONHandler(os.Stdout, &slog.HandlerOptions{
		ReplaceAttr: func(_ []string, a slog.Attr) slog.Attr {
			if a.Key == slog.LevelKey {
				nivel := strings.ToLower(a.Value.String())
				if nivel == "warning" {
					nivel = "warn"
				}
				return slog.String(slog.LevelKey, nivel)
			}
			return a
		},
	})
	slog.SetDefault(slog.New(handler).With("service", nombreServicio))
}

// logPedidos reemplaza el logger de texto de Gin: una línea JSON por pedido, con
// nivel según el código de respuesta (5xx error, 4xx warn). /health no se registra.
func logPedidos(omitir ...string) gin.HandlerFunc {
	omitidas := make(map[string]bool, len(omitir))
	for _, p := range omitir {
		omitidas[p] = true
	}
	return func(c *gin.Context) {
		inicio := time.Now()
		c.Next()
		ruta := c.Request.URL.Path
		if omitidas[ruta] {
			return
		}
		status := c.Writer.Status()
		nivel := slog.LevelInfo
		switch {
		case status >= 500:
			nivel = slog.LevelError
		case status >= 400:
			nivel = slog.LevelWarn
		}
		slog.Log(c.Request.Context(), nivel, "request",
			"method", c.Request.Method,
			"path", ruta,
			"status", status,
			"duration_ms", time.Since(inicio).Milliseconds(),
		)
	}
}
