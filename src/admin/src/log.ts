import { Request, Response, NextFunction } from 'express';

// Logs en JSON, una línea por evento, con los mismos campos en los 6 servicios de Tero:
// time, level (info, warn o error), service y msg. Las líneas de los pedidos HTTP
// agregan method, path, status y duration_ms. Así una sola consulta de CloudWatch
// Logs Insights busca en todos los servicios a la vez.

type Nivel = 'info' | 'warn' | 'error';

const SERVICIO = 'admin';

export function log(level: Nivel, msg: string, campos: Record<string, unknown> = {}): void {
  const linea = JSON.stringify({ time: new Date().toISOString(), level, service: SERVICIO, msg, ...campos });
  if (level === 'error') {
    console.error(linea);
  } else {
    console.log(linea);
  }
}

// Una línea por pedido al terminar la respuesta, con nivel según el código
// (5xx error, 4xx warn). /health no se registra.
export function logPedidos(req: Request, res: Response, next: NextFunction): void {
  const ruta = req.originalUrl.split('?')[0];
  if (ruta === '/health') {
    next();
    return;
  }
  const inicio = process.hrtime.bigint();
  res.on('finish', () => {
    const status = res.statusCode;
    let level: Nivel = 'info';
    if (status >= 500) {
      level = 'error';
    } else if (status >= 400) {
      level = 'warn';
    }
    const duration_ms = Math.round(Number(process.hrtime.bigint() - inicio) / 1e6);
    log(level, 'request', { method: req.method, path: ruta, status, duration_ms });
  });
  next();
}
