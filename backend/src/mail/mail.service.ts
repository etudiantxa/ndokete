import { Injectable, Logger } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import * as nodemailer from 'nodemailer';

@Injectable()
export class MailService {
  private readonly logger = new Logger(MailService.name);

  constructor(private config: ConfigService) {}

  async sendOtp(to: string, code: string): Promise<void> {
    try {
      const smtpHost = (this.config.get<string>('MAIL_HOST') || this.config.get<string>('SMTP_HOST') || 'smtp.gmail.com').replace(/^["']|["']$/g, '');
      const smtpPort = Number((this.config.get<any>('MAIL_PORT') || this.config.get<any>('SMTP_PORT') || '587').toString().replace(/^["']|["']$/g, ''));
      const smtpUser = (this.config.get<string>('MAIL_USER') || this.config.get<string>('SMTP_USER') || '').replace(/^["']|["']$/g, '');
      const smtpPass = (this.config.get<string>('MAIL_PASS') || this.config.get<string>('SMTP_PASS') || '').replace(/^["']|["']$/g, '');

      if (!smtpUser || !smtpPass) {
        this.logger.warn(`[E-MAIL OTP] Mail/SMTP non configuré dans .env. Code OTP pour ${to} : ${code}`);
        return;
      }

      const transporter = nodemailer.createTransport({
        host: smtpHost,
        port: smtpPort,
        secure: smtpPort === 465,
        auth: {
          user: smtpUser,
          pass: smtpPass,
        },
      });

      await transporter.sendMail({
        from: `"NDOKETE Sécurité 🇸🇳" <${smtpUser}>`,
        to,
        subject: '🔐 Code de réinitialisation de votre mot de passe NDOKETE',
        html: `
        <!DOCTYPE html>
        <html>
        <head>
          <meta charset="utf-8">
          <style>
            body { font-family: 'Segoe UI', Arial, sans-serif; background-color: #0f1117; color: #ffffff; margin: 0; padding: 20px; }
            .container { max-width: 550px; margin: 0 auto; background-color: #1a1d26; border-radius: 16px; border: 1px solid #2d3242; padding: 30px; text-align: center; }
            .logo { font-size: 28px; font-weight: bold; color: #f5a623; margin-bottom: 20px; }
            .title { font-size: 20px; font-weight: 600; margin-bottom: 12px; color: #ffffff; }
            .text { font-size: 14px; color: #a0aec0; line-height: 1.6; margin-bottom: 24px; }
            .otp-box { background-color: rgba(245, 166, 35, 0.15); border: 2px dashed #f5a623; border-radius: 12px; padding: 18px; margin: 20px 0; }
            .otp-code { font-size: 36px; font-weight: bold; letter-spacing: 8px; color: #f5a623; }
            .footer { font-size: 12px; color: #718096; margin-top: 30px; border-top: 1px solid #2d3242; padding-top: 16px; }
          </style>
        </head>
        <body>
          <div class="container">
            <div class="logo">NDOKETE 🇸🇳</div>
            <div class="title">Réinitialisation de votre mot de passe</div>
            <div class="text">
              Bonjour,<br><br>
              Vous avez demandé la réinitialisation du mot de passe associé à votre compte <strong>NDOKETE</strong>.<br>
              Voici votre code de sécurité à 6 chiffres :
            </div>
            <div class="otp-box">
              <div class="otp-code">${code}</div>
            </div>
            <div class="text">
              Ce code est valide pendant <strong>15 minutes</strong>. Saisissez-le sur la page de réinitialisation pour choisir votre nouveau mot de passe.<br><br>
              <em>Si vous n'êtes pas à l'origine de cette demande, vous pouvez ignorer cet e-mail en toute sécurité.</em>
            </div>
            <div class="footer">
              © 2026 NDOKETE — La plateforme SaaS & Marketplace des artisans sénégalais.
            </div>
          </div>
        </body>
        </html>
        `,
      });

      this.logger.log(`E-mail OTP Nodemailer envoyé avec succès à ${to}`);
    } catch (error: any) {
      this.logger.error(`Erreur envoi e-mail Nodemailer à ${to}: ${error.message}`);
      throw new Error("Échec de l'envoi de l'e-mail");
    }
  }
}
