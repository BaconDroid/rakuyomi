from pydantic import BaseModel

from ..koreader_driver import KOReaderDriver

class LocateButtonResponse(BaseModel):
    x: int
    y: int
    width: int
    height: int

async def locate_button(driver: KOReaderDriver, button_name: str) -> LocateButtonResponse:
    return await driver.query(
        f"Find the button or menu item labeled '{button_name}' and return its bounding box "
        f"(prefer an exact text match over an icon; if it is an icon, locate the icon).",
        LocateButtonResponse
    )
