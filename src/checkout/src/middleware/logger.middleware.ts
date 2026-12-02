import { Injectable, Logger, NestMiddleware } from '@nestjs/common';
import { Request, Response, NextFunction } from 'express';

@Injectable()
export class LoggerMiddleware implements NestMiddleware {
  private logger = new Logger(`HTTP`);
  use(request: Request, response: Response, next: NextFunction) {
    const startAt = process.hrtime.bigint();
    const { method, originalUrl } = request;
    const path = originalUrl.split('?')[0];

    response.on('finish', () => {
      if (path === '/health') {
        return;
      }
      const status = response.statusCode;
      const campos = {
        msg: 'request',
        method,
        path,
        status,
        duration_ms: Math.round(Number(process.hrtime.bigint() - startAt) / 1e6),
      };
      // Una línea JSON por pedido, con nivel según el código (5xx error, 4xx warn).
      if (status >= 500) {
        this.logger.error(campos);
      } else if (status >= 400) {
        this.logger.warn(campos);
      } else {
        this.logger.log(campos);
      }
    });

    next();
  }
}
