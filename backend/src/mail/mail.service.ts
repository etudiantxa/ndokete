import { Injectable, Logger } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import axios from 'axios';

@Injectable()
export class MailService {
  private readonly logger = new Logger(MailService.name);

  constructor(private config: ConfigService) {}

  async sendOtp(to: string, code: string): Promise<void> {
    const apiKey = this.config.get<string>('RESEND_API_KEY') || process.env.RESEND_API_KEY;
    const from = this.config.get<string>('MAIL_FROM') || process.env.MAIL_FROM || 'NDOKETE <onboarding@resend.dev>';

    if (!apiKey || apiKey === 'your_resend_api_key' || apiKey.trim() === '') {
      this.logger.warn(`[RESEND API] Clé RESEND_API_KEY non configurée. Code OTP pour ${to} : ${code}`);
      return;
    }

    try {
      await axios.post(
        'https://api.resend.com/emails',
        {
          from,
          to: [to],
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
        },
        {
          headers: {
            Authorization: `Bearer ${apiKey}`,
            'Content-Type': 'application/json',
          },
          timeout: 10000,
        },
      );
      this.logger.log(`E-mail OTP Resend accepté par Resend pour ${to}`);
    } catch (error: any) {
      this.logger.error(`Erreur envoi e-mail Resend à ${to}: ${error.response?.data ? JSON.stringify(error.response.data) : error.message}`);
      throw new Error("Échec de l'envoi de l'e-mail");
    }
  }
}
