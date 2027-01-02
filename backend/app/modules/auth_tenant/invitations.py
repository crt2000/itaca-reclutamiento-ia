"""Activación de un solo uso. SMTP STARTTLS real o buzón local solo en demo."""
import json
import secrets
import smtplib
import ssl
from datetime import timedelta
from email.message import EmailMessage
from pathlib import Path
from fastapi import HTTPException
from app.core.config import settings
from app.core.db import utcnow
from app.modules.auth_tenant.models import Invitation
from app.modules.auth_tenant.security import digest

def invite(db,user):
    raw=secrets.token_urlsafe(32)
    db.add(Invitation(token_hash=digest(raw),tenant_id=user.tenant_id,user_id=user.id,expires_at=utcnow()+timedelta(hours=24)))
    db.flush()
    if settings.demo_mode and not settings.smtp_host:
        directory=Path('.local_invitations')
        directory.mkdir(mode=0o700,exist_ok=True)
        with (directory/f'{user.id}.json').open('x',encoding='utf-8') as f:
            json.dump({'email':user.email,'token':raw,'endpoint':'POST /api/v1/auth/activar'},f)
        return
    if not settings.smtp_host or not settings.smtp_from:
        raise HTTPException(503,'Configure SMTP para enviar invitaciones.')
    message=EmailMessage()
    message['From']=settings.smtp_from
    message['To']=user.email
    message['Subject']='Activa tu cuenta HUB Ítaca'
    message.set_content('Código de activación de un solo uso (24 horas): '+raw+'\nUsa la pantalla de activación o el canal de activación autorizado de tu empresa. No compartas este código.')
    try:
        with smtplib.SMTP(settings.smtp_host,settings.smtp_port,timeout=10) as smtp:
            smtp.starttls(context=ssl.create_default_context())
            if settings.smtp_user:
                smtp.login(settings.smtp_user,settings.smtp_password)
            smtp.send_message(message)
    except (OSError,smtplib.SMTPException):
        raise HTTPException(503,'No se pudo enviar la invitación. Intenta nuevamente.') from None
