"""Ortak Pydantic tipleri."""
from typing import Annotated

from pydantic import AfterValidator, EmailStr


def _norm_email(v: str) -> str:
    return v.strip().lower()


# E-postalar her yerde küçük harfe çevrilip kırpılır: telefon klavyesinin
# ilk harfi büyütmesi ("Okan@…") aynı kişiye ikinci bir hesap açtırmasın
# ve girişte "şifre hatalı" hatasına yol açmasın.
NormEmail = Annotated[EmailStr, AfterValidator(_norm_email)]
