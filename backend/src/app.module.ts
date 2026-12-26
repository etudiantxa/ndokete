import { Module } from '@nestjs/common';
import { ConfigModule, ConfigService } from '@nestjs/config';
import { ThrottlerModule, ThrottlerGuard } from '@nestjs/throttler';
import { APP_GUARD } from '@nestjs/core';
import { WinstonModule } from 'nest-winston';
import * as winston from 'winston';
import * as Joi from 'joi';
import { AuthModule } from './auth/auth.module';
import { UsersModule } from './users/users.module';
import { ArtisansModule } from './artisans/artisans.module';
import { MarketplaceModule } from './marketplace/marketplace.module';
import { PaymentsModule } from './payments/payments.module';
import { NotificationsModule } from './notifications/notifications.module';
import { AnalyticsModule } from './analytics/analytics.module';
import { SyncModule } from './sync/sync.module';
import { SubscriptionsModule } from './subscriptions/subscriptions.module';
import { UploadsModule } from './uploads/uploads.module';
import { ReviewsModule } from './reviews/reviews.module';
import { PrismaModule } from './common/prisma/prisma.module';
import { AppController } from './app.controller';

@Module({
  controllers: [AppController],
  imports: [
    // Configuration avec validation Joi
    ConfigModule.forRoot({
      isGlobal: true,
      validationSchema: Joi.object({
        NODE_ENV: Joi.string().valid('development', 'production', 'test').default('development'),
        PORT: Joi.number().default(3000),
        DATABASE_URL: Joi.string().required(),
        JWT_ACCESS_SECRET: Joi.string().required(),
        JWT_REFRESH_SECRET: Joi.string().required(),
        JWT_ACCESS_EXPIRES: Joi.string().default('60m'),
        JWT_REFRESH_EXPIRES: Joi.string().default('7d'),
        REDIS_URL: Joi.string().optional().default('redis://localhost:6379'),
        CLOUDINARY_CLOUD_NAME: Joi.string().optional().default(''),
        CLOUDINARY_API_KEY: Joi.string().optional().default(''),
        CLOUDINARY_API_SECRET: Joi.string().optional().default(''),
        FIREBASE_PROJECT_ID: Joi.string().optional().default(''),
        FIREBASE_PRIVATE_KEY: Joi.string().optional().default(''),
        FIREBASE_CLIENT_EMAIL: Joi.string().optional().default(''),
        WAVE_API_KEY: Joi.string().optional(),
        WAVE_WEBHOOK_SECRET: Joi.string().optional(),
        ORANGE_MONEY_API_KEY: Joi.string().optional(),
        NDOKETE_COMMISSION_PCT: Joi.number().default(10),
        CORS_ORIGINS: Joi.string().default('http://localhost:3000'),
        SMTP_HOST: Joi.string().optional().default('smtp.gmail.com'),
        SMTP_PORT: Joi.number().optional().default(587),
        SMTP_USER: Joi.string().optional().default(''),
        SMTP_PASS: Joi.string().optional().default(''),
        MAIL_HOST: Joi.string().optional().default('smtp.gmail.com'),
        MAIL_PORT: Joi.number().optional().default(587),
        MAIL_USER: Joi.string().optional().default(''),
        MAIL_PASS: Joi.string().optional().default(''),
        RESEND_API_KEY: Joi.string().optional().default(''),
        MAIL_FROM: Joi.string().optional().default('NDOKETE <onboarding@resend.dev>'),
        RESEND_API_KEY: Joi.string().optional().default(''),
        MAIL_FROM: Joi.string().optional().default(''),
      }),
    }),

    // Logger Winston structuré
    WinstonModule.forRootAsync({
      inject: [ConfigService],
      useFactory: (config: ConfigService) => ({
        transports: [
          new winston.transports.Console({
            format: winston.format.combine(
              winston.format.timestamp(),
              winston.format.colorize(),
              winston.format.printf(({ level, message, timestamp, context }) =>
                `${timestamp} [${context || 'NDOKETE'}] ${level}: ${message}`,
              ),
            ),
          }),
          new winston.transports.File({
            filename: 'logs/error.log',
            level: 'error',
            format: winston.format.combine(
              winston.format.timestamp(),
              winston.format.json(),
            ),
          }),
          new winston.transports.File({
            filename: 'logs/combined.log',
            format: winston.format.combine(
              winston.format.timestamp(),
              winston.format.json(),
            ),
          }),
        ],
      }),
    }),

    PrismaModule,
    ThrottlerModule.forRoot([{
      ttl: 60,
      limit: 5, // Protection anti-force brute : max 5 requêtes/minute par IP
    }]),
    AuthModule,
    UsersModule,
    ArtisansModule,
    MarketplaceModule,
    PaymentsModule,
    NotificationsModule,
    AnalyticsModule,
    SyncModule,
    SubscriptionsModule,
    UploadsModule,
    ReviewsModule,
  ],
  providers: [
    {
      provide: APP_GUARD,
      useClass: ThrottlerGuard,
    },
  ],
})
export class AppModule {}
