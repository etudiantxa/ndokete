import { NestFactory } from '@nestjs/core';
import { ValidationPipe } from '@nestjs/common';
import { SwaggerModule, DocumentBuilder } from '@nestjs/swagger';
import { IoAdapter } from '@nestjs/platform-socket.io';
import { WINSTON_MODULE_NEST_PROVIDER } from 'nest-winston';
import { execSync } from 'child_process';
import helmet from 'helmet';
import { AppModule } from './app.module';
import { ResponseInterceptor } from './common/interceptors/response.interceptor';
import { AllExceptionsFilter } from './common/filters/http-exception.filter';

async function bootstrap() {
  const app = await NestFactory.create(AppModule, { bufferLogs: true });

  // Logger Winston
  app.useLogger(app.get(WINSTON_MODULE_NEST_PROVIDER));

  // Middleware CORS preflight universel pour intercepter toutes les requêtes OPTIONS
  app.use((req: any, res: any, next: any) => {
    if (req.method === 'OPTIONS') {
      res.header('Access-Control-Allow-Origin', req.headers.origin || '*');
      res.header('Access-Control-Allow-Methods', 'GET,POST,PUT,PATCH,DELETE,OPTIONS,HEAD');
      res.header('Access-Control-Allow-Headers', req.headers['access-control-request-headers'] || '*');
      res.header('Access-Control-Allow-Credentials', 'true');
      return res.status(204).send();
    }
    next();
  });

  // Sécurité & CORS permissif pour le web et mobile
  app.use(helmet({ crossOriginResourcePolicy: false }));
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

  // Synchronisation Prisma synchrone pour garantir que les tables existent avant d'écouter
  try {
    console.log('🔄 Synchronisation Prisma avec la base Supabase...');
    execSync('npx prisma db push --accept-data-loss', { stdio: 'inherit' });
    console.log('✅ Base de données synchronisée avec succès');
  } catch (e) {
    console.error('⚠️ Erreur synchronisation Prisma:', e);
  }

  const port = process.env.PORT || 3000;
  await app.listen(port);
  console.log(`🚀 NDOKETE API démarrée sur http://localhost:${port}`);
  console.log(`📖 Swagger docs: http://localhost:${port}/api/docs`);
  }
}
bootstrap();
