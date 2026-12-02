import { LoggerService } from '@nestjs/common';

// Logs en JSON, una línea por evento, con los mismos campos en los 6 servicios de Tero:
// time, level (info, warn o error), service y msg. Las líneas de los pedidos HTTP
// agregan method, path, status y duration_ms. Si el mensaje es un objeto, sus campos
// se agregan a la línea. El contexto de Nest (por ejemplo "HTTP") va en "context".

type Nivel = 'debug' | 'info' | 'warn' | 'error';

export class JsonLogger implements LoggerService {
  log(message: unknown, ...params: unknown[]): void {
    this.escribir('info', message, params);
  }

  error(message: unknown, ...params: unknown[]): void {
    this.escribir('error', message, params);
  }

  warn(message: unknown, ...params: unknown[]): void {
    this.escribir('warn', message, params);
  }

  debug(message: unknown, ...params: unknown[]): void {
    this.escribir('debug', message, params);
  }

  verbose(message: unknown, ...params: unknown[]): void {
    this.escribir('debug', message, params);
  }

  private escribir(level: Nivel, message: unknown, params: unknown[]): void {
    const linea: Record<string, unknown> = { time: new Date().toISOString(), level, service: 'checkout' };
    // Nest pasa el contexto como último parámetro y, en los errores, la traza antes.
    const contexto = params.length > 0 ? params[params.length - 1] : undefined;
    if (typeof contexto === 'string') {
      linea.context = contexto;
    }
    if (level === 'error' && params.length > 1 && typeof params[0] === 'string') {
      linea.stack = params[0];
    }
    if (message !== null && typeof message === 'object' && !(message instanceof Error)) {
      Object.assign(linea, { msg: '' }, message);
    } else if (message instanceof Error) {
      linea.msg = message.message;
      linea.stack = message.stack;
    } else {
      linea.msg = String(message);
    }
    const texto = JSON.stringify(linea);
    if (level === 'error') {
      console.error(texto);
    } else {
      console.log(texto);
    }
  }
}
