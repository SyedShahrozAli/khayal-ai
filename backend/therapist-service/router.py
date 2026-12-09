"""
therapist-service routes — Port 8003

Therapist profile:
  GET    /therapists/                       → list all verified therapists
  POST   /therapists/profile                → create/update own therapist profile
  GET    /therapists/{uid}                  → get a specific therapist's profile

Availability slots (therapist manages their own):
  GET    /therapists/{uid}/slots            → list available slots for a therapist
  POST   /therapists/slots                  → add a slot (therapist only)

Appointments:
  POST   /therapists/appointments           → seeker books an appointment
  GET    /therapists/appointments/mine      → list own appointments (seeker or therapist)
  PATCH  /therapists/appointments/{id}/status → therapist updates status

Mobile API (through the gateway's /api prefix):
  GET    /therapist/directory
  GET    /therapist/directory/{therapistId}/availability
  GET    /seeker/appointments               → authenticated seeker's appointments
  POST   /seeker/appointments               → atomically book an open slot
"""
import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))

from datetime import date, datetime, time, timezone
from fastapi import APIRouter, Depends, HTTPException, Query, status
from firebase_admin import firestore
from core.dependencies import get_current_user
from core.database import get_collection
from core.firebase import init_firebase
from models import (
    TherapistProfileCreate, TherapistProfileResponse,
    SlotCreate, SlotResponse,
    AppointmentCreate, AppointmentResponse, AppointmentStatusUpdate,
    DirectoryAvailabilityResponse, SeekerAppointmentCreate,
    SeekerAppointmentResponse, TherapistDirectoryResponse,
)
import crud
from typing import List

router = APIRouter(prefix="/therapists", tags=["therapists"])
mobile_router = APIRouter(tags=["mobile therapist directory"])


def _firestore():
    init_firebase()
    return firestore.client()


@mobile_router.get(
    "/therapist/directory",
    response_model=TherapistDirectoryResponse,
)
def therapist_directory():
    profiles = _firestore().collection("publicTherapistProfiles").stream()
    therapists = []
    for profile in profiles:
        data = profile.to_dict()
        data["therapistId"] = data.get("therapistId", profile.id)
        therapists.append(data)
    return {"therapists": therapists}


@mobile_router.get(
    "/therapist/directory/{therapist_id}/availability",
    response_model=DirectoryAvailabilityResponse,
)
def therapist_availability(
    therapist_id: str,
    from_date: str = Query(alias="from"),
    to_date: str = Query(alias="to"),
):
    try:
        start = date.fromisoformat(from_date)
        end = date.fromisoformat(to_date)
    except ValueError as exc:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Dates must use YYYY-MM-DD format.",
        ) from exc
    if end < start:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="'to' must be on or after 'from'.",
        )

    db = _firestore()
    if not db.collection("publicTherapistProfiles").document(therapist_id).get().exists:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Therapist not found.",
        )
    slots = db.collection("scheduleSlots").where(
        "therapistId", "==", therapist_id
    ).stream()
    available = []
    for slot in slots:
        data = slot.to_dict()
        slot_date = data.get("date")
        if (
            data.get("isAvailable") is True
            and isinstance(slot_date, str)
            and from_date <= slot_date <= to_date
        ):
            available.append({
                "id": slot.id,
                "date": slot_date,
                "startTime": data["startTime"],
                "endTime": data["endTime"],
                "sessionFormat": data["sessionFormat"],
                "sessionFeePkr": data["sessionFeePkr"],
            })
    available.sort(key=lambda slot: (slot["date"], slot["startTime"]))
    return {"slots": available}


@mobile_router.get(
    "/seeker/appointments",
    response_model=dict[str, List[SeekerAppointmentResponse]],
)
def seeker_appointments(user: dict = Depends(get_current_user)):
    documents = _firestore().collection("appointments").where(
        "seekerId", "==", user["uid"]
    ).stream()
    appointments = []
    for document in documents:
        data = document.to_dict()
        data["id"] = document.id
        appointments.append(data)
    return {"appointments": appointments}


@mobile_router.post(
    "/seeker/appointments",
    response_model=SeekerAppointmentResponse,
    status_code=status.HTTP_201_CREATED,
)
def book_seeker_appointment(
    body: SeekerAppointmentCreate,
    user: dict = Depends(get_current_user),
):
    db = _firestore()
    profile_ref = db.collection("publicTherapistProfiles").document(
        body.therapistId
    )
    profile = profile_ref.get()
    if not profile.exists:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Therapist not found.",
        )
    therapist = profile.to_dict()
    slot_ref = db.collection("scheduleSlots").document(body.slotId)
    appointment_ref = db.collection("appointments").document()
    notification_ref = db.collection("therapistNotifications").document()
    transaction = db.transaction()

    @firestore.transactional
    def create_booking(tx):
        slot_snapshot = slot_ref.get(transaction=tx)
        if not slot_snapshot.exists:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Availability slot not found.",
            )
        slot = slot_snapshot.to_dict()
        if slot.get("therapistId") != body.therapistId:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Availability slot not found for this therapist.",
            )
        if slot.get("isAvailable") is not True:
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="This availability slot has already been booked.",
            )
        slot_format = slot["sessionFormat"]
        if slot_format not in ("both", body.sessionFormat):
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="This slot does not support the selected session format.",
            )

        try:
            scheduled_at = datetime.combine(
                date.fromisoformat(slot["date"]),
                time.fromisoformat(slot["startTime"]),
                tzinfo=timezone.utc,
            )
            end_time = time.fromisoformat(slot["endTime"])
        except (KeyError, TypeError, ValueError) as exc:
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="This slot has invalid date or time data.",
            ) from exc
        start_minutes = scheduled_at.hour * 60 + scheduled_at.minute
        end_minutes = end_time.hour * 60 + end_time.minute
        duration_minutes = end_minutes - start_minutes
        if duration_minutes <= 0:
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="This slot has invalid date or time data.",
            )

        now = datetime.now(timezone.utc)
        if scheduled_at <= now:
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="This availability slot has already passed.",
            )
        appointment = {
            "seekerId": user["uid"],
            "therapistId": body.therapistId,
            "therapistName": therapist["displayName"],
            "therapistAvatarUrl": therapist.get("avatarUrl"),
            "slotId": body.slotId,
            "scheduledAt": scheduled_at,
            "durationMinutes": duration_minutes,
            "sessionFormat": body.sessionFormat,
            "status": "confirmed",
            "consentToShareData": body.consentToShareData,
            "createdAt": now,
        }
        tx.update(slot_ref, {
            "isAvailable": False,
            "bookedAppointmentId": appointment_ref.id,
        })
        tx.create(appointment_ref, appointment)
        tx.create(notification_ref, {
            "therapistId": body.therapistId,
            "type": "appointment",
            "title": "New session booking",
            "body": "A seeker booked an available session.",
            "data": {
                "appointmentId": appointment_ref.id,
                "slotId": body.slotId,
            },
            "isRead": False,
            "createdAt": now,
        })
        return appointment

    appointment = create_booking(transaction)
    appointment["id"] = appointment_ref.id
    return appointment


# ── Therapist Profile ─────────────────────────────────────────────────────────

@router.get("/", response_model=List[TherapistProfileResponse])
async def list_therapists(
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    user: dict = Depends(get_current_user),
):
    col = get_collection("therapists")
    skip = (page - 1) * page_size
    docs = await crud.list_therapists(col, skip=skip, limit=page_size)
    return [TherapistProfileResponse(**d) for d in docs]


@router.post("/profile", response_model=TherapistProfileResponse)
async def upsert_profile(body: TherapistProfileCreate, user: dict = Depends(get_current_user)):
    col = get_collection("therapists")
    doc = await crud.upsert_therapist(col, user["uid"], body.model_dump())
    return TherapistProfileResponse(**doc)


@router.get("/{uid}", response_model=TherapistProfileResponse)
async def get_therapist(uid: str, user: dict = Depends(get_current_user)):
    col = get_collection("therapists")
    doc = await crud.get_therapist(col, uid)
    if not doc:
        raise HTTPException(status_code=404, detail="Therapist not found.")
    return TherapistProfileResponse(**doc)


# ── Slots ─────────────────────────────────────────────────────────────────────

@router.get("/{uid}/slots", response_model=List[SlotResponse])
async def list_slots(
    uid: str,
    available_only: bool = Query(True),
    user: dict = Depends(get_current_user),
):
    col = get_collection("therapist_slots")
    docs = await crud.list_slots(col, therapist_id=uid, available_only=available_only)
    return [SlotResponse(**d) for d in docs]


@router.post("/slots", response_model=SlotResponse, status_code=status.HTTP_201_CREATED)
async def add_slot(body: SlotCreate, user: dict = Depends(get_current_user)):
    col = get_collection("therapist_slots")
    doc = await crud.create_slot(col, user["uid"], body.model_dump())
    return SlotResponse(**doc)


# ── Appointments ──────────────────────────────────────────────────────────────

@router.post("/appointments", response_model=AppointmentResponse, status_code=status.HTTP_201_CREATED)
async def book_appointment(body: AppointmentCreate, user: dict = Depends(get_current_user)):
    appts_col = get_collection("appointments")
    slots_col = get_collection("therapist_slots")
    doc = await crud.create_appointment(appts_col, slots_col, user["uid"], body.model_dump())
    return AppointmentResponse(**doc)


@router.get("/appointments/mine", response_model=List[AppointmentResponse])
async def my_appointments(
    role: str = Query("seeker", pattern="^(seeker|therapist)$"),
    user: dict = Depends(get_current_user),
):
    col = get_collection("appointments")
    docs = await crud.list_appointments(col, user["uid"], role)
    return [AppointmentResponse(**d) for d in docs]


@router.patch("/appointments/{appt_id}/status", response_model=AppointmentResponse)
async def update_status(
    appt_id: str,
    body: AppointmentStatusUpdate,
    user: dict = Depends(get_current_user),
):
    col = get_collection("appointments")
    doc = await crud.update_appointment_status(col, appt_id, body.status.value)
    if not doc:
        raise HTTPException(status_code=404, detail="Appointment not found.")
    return AppointmentResponse(**doc)
