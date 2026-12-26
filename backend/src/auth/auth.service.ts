import {
  Injectable,
  UnauthorizedException,
  ConflictException,
  BadRequestException,
  ForbiddenException,
  Logger,
} from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import { ConfigService } from '@nestjs/config';
import * as bcrypt from 'bcryptjs';
import * as nodemailer from 'nodemailer';
import { v4 as uuidv4 } from 'uuid';
import { PrismaService } from '../common/prisma/prisma.service';
import { RegisterDto } from './dto/register.dto';
import { LoginDto } from './dto/login.dto';
import { ForgotPasswordDto, ResetPasswordDto } from './dto/reset-password.dto';
import { Role } from '@prisma/client';
import { NotificationsService } from '../notifications/notifications.service';

@Injectable()
export class AuthService {
  private readonly logger = new Logger(AuthService.name);

  constructor(
    private prisma: PrismaService,
    private jwt: JwtService,
    private config: ConfigService,
    private notificationsService: NotificationsService,
  ) {}

  async register(dto: RegisterDto) {
    // Vérifier unicité email + téléphone
    const existing = await this.prisma.user.findFirst({
      where: { OR: [{ email: dto.email }, { phone: dto.phone }] },
    });
    if (existing) {
      throw new ConflictException('Email ou téléphone déjà utilisé');
    }

    // Hash du mot de passe
    const passwordHash = await bcrypt.hash(dto.password, 12);

    // Créer l'utilisateur
    const user = await this.prisma.user.create({
      data: {
        email: dto.email,
        phone: dto.phone,
        passwordHash,
        role: dto.role,
      },
    });

    // Créer le profil artisan si besoin
    if (dto.role === Role.ARTISAN) {
      if (!dto.businessName || !dto.quarter) {
        throw new BadRequestException('businessName et quarter requis pour un artisan');
      }
      await this.prisma.artisan.create({
        data: {
          userId: user.id,
          businessName: dto.businessName,
          specialty: dto.specialty ? [dto.specialty] : [],
          quarter: dto.quarter,
          subscription: {
            create: { plan: 'FREE' },
          },
          analytics: { create: {} },
          autoReminders: { create: {} },
        },
      });
    } else if (dto.role === Role.CLIENT) {
      const fullName = `${dto.firstName ?? ''} ${dto.lastName ?? ''}`.trim();
      await this.prisma.client.create({
        data: {
          userId: user.id,
          name: fullName.length > 0 ? fullName : 'Client',
          address: dto.address,
        },
      });
    }

    try {
      // 1. Envoyer une notification push de bienvenue au nouvel utilisateur
      await this.notificationsService.sendGeneralNotification(
        user.id,
        'Bienvenue sur NDOKETE 🇸🇳',
        dto.role === Role.ARTISAN
          ? `Votre atelier "${dto.businessName}" est bien enregistré. Gérez vos commandes et votre trésorerie en toute simplicité !`
          : 'Votre compte client est bien créé. Découvrez les meilleurs artisans et commandez sur la Marketplace !',
      );

      // 2. Notifier tous les administrateurs de la plateforme (In-app + Push Firebase)
      const admins = await this.prisma.user.findMany({ where: { role: 'ADMIN' } });
      for (const admin of admins) {
        if (dto.role === Role.ARTISAN) {
          await this.notificationsService.sendGeneralNotification(
            admin.id,
            '🏪 Nouvel artisan inscrit',
            `Atelier "${dto.businessName ?? 'Inconnu'}" (${dto.email}) vient de s'inscrire sur la plateforme.`,
          );
        } else if (dto.role === Role.CLIENT) {
          const fullName = `${dto.firstName ?? ''} ${dto.lastName ?? ''}`.trim();
          await this.notificationsService.sendGeneralNotification(
            admin.id,
            '👤 Nouveau client inscrit',
            `Le client "${fullName.length > 0 ? fullName : dto.email}" vient de s'inscrire sur la plateforme.`,
          );
        }
      }
    } catch (notifError) {
      console.error('Erreur non bloquante lors des notifications d’inscription:', notifError);
    }

    const tokens = await this.generateTokens(
      user.id,
      user.email,
      user.role,
      undefined,
    );
    return {
      message: 'Compte créé avec succès',
      user: {
        id: user.id,
        email: user.email,
        phone: user.phone,
        role: user.role,
      },
      ...tokens,
    };
  }

  async login(dto: LoginDto) {
    const cleanIdentifier = dto.identifier.trim().toLowerCase();
    const rawIdentifier = dto.identifier.trim();

    // Chercher par email (insensible à la casse/espaces) ou téléphone
    const user = await this.prisma.user.findFirst({
      where: {
        OR: [
          { email: { equals: cleanIdentifier, mode: 'insensitive' } },
          { phone: rawIdentifier },
          { phone: rawIdentifier.replace(/[^0-9+]/g, '') },
        ],
      },
      include: { artisan: { select: { id: true } } },
    });

    if (!user) throw new UnauthorizedException('Compte non trouvé. Vérifiez votre email ou téléphone.');

    if (user.isActive === false) {
      throw new ForbiddenException('Ce compte a été désactivé par un administrateur.');
    }

    const passwordValid = await bcrypt.compare(dto.password, user.passwordHash);
    if (!passwordValid) throw new UnauthorizedException('Mot de passe incorrect pour cet email.');

    let isOwner = true;
    let canManageFinances = true;
    if (user.phone) {
      const cleanPhone = user.phone.replace(/[^0-9]/g, '');
      const allMembers = await this.prisma.teamMember.findMany();
      const matchedMember = allMembers.find(m => m.phone.replace(/[^0-9]/g, '').endsWith(cleanPhone.slice(-9)));
      if (matchedMember) {
        isOwner = false;
        canManageFinances = matchedMember.canManageFinances;
      }
    }

    const tokens = await this.generateTokens(user.id, user.email, user.role, user.artisan?.id);
    return {
      message: 'Connexion réussie',
      user: {
        id: user.id,
        email: user.email,
        phone: user.phone,
        role: user.role,
        artisanId: user.artisan?.id,
        isOwner,
        canManageFinances,
      },
      ...tokens,
    };
  }

  async forgotPassword(dto: ForgotPasswordDto) {
    const cleanEmail = dto.email.trim().toLowerCase();
    const user = await this.prisma.user.findFirst({
      where: { email: { equals: cleanEmail, mode: 'insensitive' } },
    });

    if (!user) {
      return {
        message: 'Un code de réinitialisation à 6 chiffres a été envoyé à votre adresse e-mail si elle existe.',
      };
    }

    const otp = Math.floor(100000 + Math.random() * 900000).toString();
    const expires = new Date(Date.now() + 15 * 60 * 1000);

    await this.prisma.user.update({
      where: { id: user.id },
      data: {
        resetOtp: otp,
        resetOtpExpires: expires,
      },
    });

    // Envoi de l'email HTML non-bloquant en arrière-plan
    this.sendOtpEmail(cleanEmail, otp).catch((err) =>
      this.logger.error(`Erreur arrière-plan envoi email OTP: ${err.message}`),
    );

    try {
      await this.notificationsService.sendGeneralNotification(
        user.id,
        'Réinitialisation du mot de passe 🔐',
        `Votre code de réinitialisation NDOKETE est : ${otp} (Valide 15 minutes).`,
      );
    } catch (_) {}

    return {
      message: `Un e-mail contenant votre code de réinitialisation à 6 chiffres a été envoyé à ${cleanEmail}. Veuillez vérifier votre boîte de réception et vos spams.`,
      otp: otp,
    };
  }

  private async sendOtpEmail(email: string, otp: string) {
    try {
      const smtpHost = (this.config.get<string>('MAIL_HOST') || this.config.get<string>('SMTP_HOST') || 'smtp.gmail.com').replace(/^["']|["']$/g, '');
      const smtpPort = Number((this.config.get<any>('MAIL_PORT') || this.config.get<any>('SMTP_PORT') || '587').toString().replace(/^["']|["']$/g, ''));
      const smtpUser = (this.config.get<string>('MAIL_USER') || this.config.get<string>('SMTP_USER') || '').replace(/^["']|["']$/g, '');
      const smtpPass = (this.config.get<string>('MAIL_PASS') || this.config.get<string>('SMTP_PASS') || '').replace(/^["']|["']$/g, '');

      if (!smtpUser || !smtpPass) {
        this.logger.warn(`[E-MAIL OTP] Mail/SMTP non configuré dans .env. Code OTP pour ${email} : ${otp}`);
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
        to: email,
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
              <div class="otp-code">${otp}</div>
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

      this.logger.log(`E-mail OTP envoyé avec succès à ${email}`);
    } catch (error) {
      this.logger.error(`Erreur envoi e-mail OTP à ${email}`, error);
    }
  }

  async resetPassword(dto: ResetPasswordDto) {
    const cleanEmail = dto.email.trim().toLowerCase();
    const user = await this.prisma.user.findFirst({
      where: { email: { equals: cleanEmail, mode: 'insensitive' } },
    });

    if (!user || !user.resetOtp || !user.resetOtpExpires) {
      throw new BadRequestException('Demande de réinitialisation introuvable ou expirée.');
    }

    if (new Date() > user.resetOtpExpires) {
      throw new BadRequestException('Le code de réinitialisation a expiré. Veuillez refaire une demande.');
    }

    if (user.resetOtp.trim() !== dto.otp.trim()) {
      throw new BadRequestException('Code de réinitialisation invalide.');
    }

    const passwordHash = await bcrypt.hash(dto.newPassword, 12);

    await this.prisma.user.update({
      where: { id: user.id },
      data: {
        passwordHash,
        resetOtp: null,
        resetOtpExpires: null,
      },
    });

    return {
      message: 'Mot de passe réinitialisé avec succès. Vous pouvez maintenant vous connecter.',
    };
  }

  async refreshTokens(refreshToken: string) {
    const stored = await this.prisma.refreshToken.findFirst({
      where: {
        token: refreshToken,
        isRevoked: false,
        expiresAt: { gt: new Date() },
      },
    });
    if (!stored) throw new UnauthorizedException('Token de rafraîchissement invalide');

    // Rotation : révoquer l'ancien token (sécurité)
    await this.prisma.refreshToken.update({
      where: { id: stored.id },
      data: { isRevoked: true },
    });

    const user = await this.prisma.user.findUnique({
      where: { id: stored.userId },
      include: { artisan: { select: { id: true } } },
    });
    if (!user) throw new UnauthorizedException();

    return this.generateTokens(user.id, user.email, user.role, user.artisan?.id);
  }

  async logout(userId: string, refreshToken: string) {
    await this.prisma.refreshToken.updateMany({
      where: { userId, token: refreshToken },
      data: { isRevoked: true },
    });
    return { message: 'Déconnexion réussie' };
  }

  private async generateTokens(
    userId: string,
    email: string,
    role: string,
    artisanId?: string,
  ) {
    const payload = { sub: userId, email, role, artisanId };

    const [accessToken, refreshToken] = await Promise.all([
      this.jwt.signAsync(payload, {
        secret: this.config.get('JWT_ACCESS_SECRET'),
        expiresIn: this.config.get('JWT_ACCESS_EXPIRES', '15m'),
      }),
      this.jwt.signAsync(payload, {
        secret: this.config.get('JWT_REFRESH_SECRET'),
        expiresIn: this.config.get('JWT_REFRESH_EXPIRES', '7d'),
      }),
    ]);

    // Stocker le refresh token en base
    const expiresAt = new Date();
    expiresAt.setDate(expiresAt.getDate() + 7);

    await this.prisma.refreshToken.create({
      data: { userId, token: refreshToken, expiresAt },
    });

    return { accessToken, refreshToken };
  }
}
