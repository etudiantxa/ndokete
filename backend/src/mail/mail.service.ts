import { Injectable, Logger } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import axios from 'axios';

@Injectable()
export class MailService {
  private readonly logger = new Logger(MailService.name);

  constructor(private config: ConfigService) {}

  async sendOtp(to: string, code: string): Promise<void> {
    const apiKey = this.config.get<string>('RESEND_API_KEY') || process.env.RESEND_API_KEY;
    const from = this.config.get<string>('MAIL_FROM') || process.env.MAIL_FROM || 'NDOKETE <contact@ndokete.com>';

    if (!apiKey || apiKey === 'your_resend_api_key' || apiKey.trim() === '') {
      this.logger.warn(`[RESEND API] RESEND_API_KEY non configurée. Code OTP pour ${to} : ${code}`);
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

  async sendWelcomeEmail(to: string, role: string, nameOrBusiness?: string): Promise<void> {
    const apiKey = this.config.get<string>('RESEND_API_KEY') || process.env.RESEND_API_KEY;
    const from = this.config.get<string>('MAIL_FROM') || process.env.MAIL_FROM || 'NDOKETE <contact@ndokete.com>';

    if (!apiKey || apiKey === 'your_resend_api_key' || apiKey.trim() === '') {
      this.logger.warn(`[RESEND API] RESEND_API_KEY non configurée. E-mail de bienvenue non envoyé à ${to}`);
      return;
    }

    const isArtisan = role === 'ARTISAN';
    const isAdmin = role === 'ADMIN';

    const subject = isArtisan
      ? '👋 Bienvenue sur NDOKETE — Votre atelier digital est prêt ! 🇸🇳'
      : isAdmin
      ? '👑 Bienvenue sur le Panneau d’Administration NDOKETE 🇸🇳'
      : '👋 Bienvenue sur NDOKETE — Découvrez le sur-mesure sénégalais ! 🇸🇳';

    const titleText = isArtisan
      ? `Félicitations pour votre atelier !`
      : isAdmin
      ? `Compte Administrateur Activé`
      : `Bienvenue chez NDOKETE !`;

    const bodyHtml = isArtisan
      ? `
        Bonjour <strong>${nameOrBusiness || 'Artisan'}</strong>,<br><br>
        Toute l'équipe <strong>NDOKETE</strong> est honorée de vous compter parmi nos artisans d'exception ! 🇸🇳<br><br>
        Votre atelier digital est désormais opérationnel. Voici ce que vous pouvez faire dès maintenant :
        <ul style="text-align: left; color: #a0aec0; font-size: 14px; line-height: 1.8;">
          <li>✨ <strong>Dictée Vocale</strong> : Prenez les mensurations de vos clients à la voix en wolof ou français.</li>
          <li>📦 <strong>Carnet de Commandes</strong> : Suivez vos livraisons et recevez des rappels automatiques.</li>
          <li>🛍️ <strong>Marketplace</strong> : Publiez vos vêtements et vendez au Sénégal et à la Diaspora.</li>
        </ul>
      `
      : isAdmin
      ? `
        Bonjour <strong>${nameOrBusiness || 'Administrateur'}</strong>,<br><br>
        Votre compte administrateur <strong>NDOKETE</strong> a été créé avec succès.<br>
        Vous avez accès à la supervision complète des ateliers, du catalogue marketplace et du tableau financier.
      `
      : `
        Bonjour <strong>${nameOrBusiness || 'Cher Client'}</strong>,<br><br>
        Bienvenue sur <strong>NDOKETE</strong>, la première plateforme dédiée au sur-mesure et à l'artisanat sénégalais 🇸🇳.<br><br>
        Découvrez nos stylistes et couturiers talentueux, commandez vos tenues personnalisées et suivez l'avancement de vos vêtements en temps réel !
      `;

    try {
      await axios.post(
        'https://api.resend.com/emails',
        {
          from,
          to: [to],
          subject,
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
              .btn { display: inline-block; background-color: #f5a623; color: #000000; font-weight: bold; padding: 12px 24px; border-radius: 8px; text-decoration: none; margin-top: 16px; }
              .footer { font-size: 12px; color: #718096; margin-top: 30px; border-top: 1px solid #2d3242; padding-top: 16px; }
            </style>
          </head>
          <body>
            <div class="container">
              <div class="logo">NDOKETE 🇸🇳</div>
              <div class="title">${titleText}</div>
              <div class="text">
                ${bodyHtml}
              </div>
              <a href="https://ndokete.com" class="btn">Accéder à mon espace</a>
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
      this.logger.log(`E-mail de bienvenue envoyé avec succès à ${to} (${role})`);
    } catch (error: any) {
      this.logger.error(`Erreur envoi e-mail de bienvenue à ${to}: ${error.response?.data ? JSON.stringify(error.response.data) : error.message}`);
    }
  }
}
