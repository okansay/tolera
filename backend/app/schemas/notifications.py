from pydantic import BaseModel, Field


class PushTokenRegister(BaseModel):
    token: str = Field(min_length=10)
    platform: str = Field(pattern="^(ios|android)$")


class PushTokenDelete(BaseModel):
    token: str
