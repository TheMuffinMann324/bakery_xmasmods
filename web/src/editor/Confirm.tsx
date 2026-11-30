import { Button } from '@/components/ui/button'
import { Dialog, DialogContent, DialogDescription, DialogFooter, DialogHeader, DialogTitle } from '@/components/ui/dialog'

export default function Confirm({ open, onOpenChange, title, text, confirm, onConfirm }: {
  open: boolean; onOpenChange: (v: boolean) => void; title: string; text: string; confirm: string; onConfirm: () => void
}) {
  return (
    <Dialog open={open} onOpenChange={onOpenChange}>
      <DialogContent className="sm:max-w-sm">
        <DialogHeader>
          <DialogTitle>{title}</DialogTitle>
          <DialogDescription>{text}</DialogDescription>
        </DialogHeader>
        <DialogFooter>
          <Button variant="ghost" onClick={() => onOpenChange(false)}>Cancel</Button>
          <Button variant="destructive" onClick={() => { onOpenChange(false); onConfirm() }}>{confirm}</Button>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  )
}
