import { NestFactory } from '@nestjs/core';
import { ValidationPipe } from '@nestjs/common';
import { SwaggerModule, DocumentBuilder } from '@nestjs/swagger';
import { IoAdapter } from '@nestjs/platform-socket.io';
import { WINSTON_MODULE_NEST_PROVIDER } from 'nest-winston';
import { spawn } from 'child_process';
import helmet from 'helmet';
import { AppModule } from './app.module';
import { ResponseInterceptor } from './common/interceptors/response.interceptor';
import { AllExceptionsFilter } from './common/filters/http-exception.filter';

async function bootstrap() {
  const app = await NestFactory.create(AppModule, { bufferLogs: true });

  // Logger Winston
  app.useLogger(app.get(WINSTON_MODULE_NEST_PROVIDER));

  // Middleware CORS preflight universel conforme aux normes W3C / Web (sans joker * avec credentials)
  app.use((req: any, res: any, next: any) => {
    const origin = req.headers.origin || 'https://www.ndokete.com';
    res.header('Access-Control-Allow-Origin', origin);
    res.header('Access-Control-Allow-Methods', 'GET,POST,PUT,PATCH,DELETE,OPTIONS,HEAD');
    res.header('Access-Control-Allow-Headers', req.headers['access-control-request-headers'] || 'Content-Type, Authorization, X-Requested-With, Accept, x-artisan-id, X-Artisan-Id');
    res.header('Access-Control-Allow-Credentials', 'true');

    if (req.method === 'OPTIONS') {
      return res.status(204).send();
    }
    next();
  });

  // En-têtes de sécurité renforcés via Helmet (XSS, Clickjacking, MIME sniffing, HSTS)
  app.use(
    helmet({
      crossOriginResourcePolicy: false,
      contentSecurityPolicy: false,
      frameguard: { action: 'deny' },
      xssFilter: true,
      noSniff: true,
      referrerPolicy: { policy: 'strict-origin-when-cross-origin' },
      hsts: {
        maxAge: 31536000,
        includeSubDomains: true,
        preload: true,
      },
    }),
  );
  app.enableCors({
    origin: true,
    methods: 'GET,HEAD,PUT,PATCH,POST,DELETE,OPTIONS',
    allowedHeaders: '*',
    credentials: true,
  });

  // WebSocket (Socket.io pour notifications temps réel)
  app.useWebSocketAdapter(new IoAdapter(app));

  // Validation globale des DTOs
  app.useGlobalPipes(
    new ValidationPipe({
      whitelist: true,
      forbidNonWhitelisted: true,
      transform: true,
      transformOptions: { enableImplicitConversion: true },
    }),
  );
  app.useGlobalInterceptors(new ResponseInterceptor());
  app.useGlobalFilters(new AllExceptionsFilter());

  // Préfixe global API
  app.setGlobalPrefix('api/v1');

  // Documentation Swagger
  const config = new DocumentBuilder()
    .setTitle('NDOKETE API')
    .setDescription('API pour la plateforme NDOKETE — artisans sénégalais')
    .setVersion('1.0')
    .addBearerAuth(
      { type: 'http', scheme: 'bearer', bearerFormat: 'JWT' },
      'access-token',
    )
    .addTag('auth', 'Authentification & autorisation')
    .addTag('artisans', 'Gestion atelier artisan')
    .addTag('marketplace', 'Marketplace produits')
    .addTag('payments', 'Paiements Wave & Orange Money')
    .addTag('notifications', 'Notifications push & SMS')
    .addTag('analytics', 'KPIs & rapports')
    .addTag('sync', 'Synchronisation offline')
    .build();
  const document = SwaggerModule.createDocument(app, config);
  SwaggerModule.setup('api/docs', app, document);

  const port = process.env.PORT || 3000;
  await app.listen(port);
  console.log(`🚀 NDOKETE API démarrée sur http://localhost:${port}`);
  console.log(`📖 Swagger docs: http://localhost:${port}/api/docs`);

  // Synchronisation Prisma asynchrone en arrière-plan (non bloquante)
  try {
    console.log('🔄 Lancement de la synchronisation Prisma en arrière-plan...');
    const prismaProcess = spawn('npx', ['prisma', 'db', 'push', '--accept-data-loss'], {
      shell: true,
    });
    prismaProcess.stdout.on('data', (data) => console.log(`Prisma: ${data}`));
    prismaProcess.stderr.on('data', (data) => console.error(`Prisma Error: ${data}`));
  } catch (e) {
    console.error('Erreur lancement background prisma:', e);
  }
}
bootstrap();
