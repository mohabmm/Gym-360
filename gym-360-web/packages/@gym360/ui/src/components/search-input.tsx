'use client';

import { useState, useEffect, type ChangeEvent } from 'react';
import { uiText } from '../lib/ui-text';
import { cn } from '../lib/utils';
import { Search, X } from 'lucide-react';
import { useDebounce } from '../hooks/use-debounce';

interface SearchInputProps {
  value?: string;
  onChange: (value: string) => void;
  placeholder?: string;
  delay?: number;
  className?: string;
}

export function SearchInput({
  value: controlledValue,
  onChange,
  placeholder,
  delay = 300,
  className,
}: SearchInputProps) {
  const t = uiText.use();
  const [localValue, setLocalValue] = useState(controlledValue ?? '');
  const debouncedValue = useDebounce(localValue, delay);

  useEffect(() => {
    onChange(debouncedValue);
  }, [debouncedValue, onChange]);

  useEffect(() => {
    if (controlledValue !== undefined && controlledValue !== localValue) {
      setLocalValue(controlledValue);
    }
  }, [controlledValue]);

  const handleChange = (e: ChangeEvent<HTMLInputElement>) => {
    setLocalValue(e.target.value);
  };

  const handleClear = () => {
    setLocalValue('');
    onChange('');
  };

  return (
    <div className={cn('relative', className)}>
      <Search className="absolute start-3 top-1/2 -translate-y-1/2 h-4 w-4 text-muted-foreground" />
      <input
        type="text"
        value={localValue}
        onChange={handleChange}
        placeholder={placeholder ?? t.search}
        className="h-9 w-full rounded-lg border border-input bg-background ps-9 pe-8 text-sm shadow-sm placeholder:text-muted-foreground focus-visible:outline-none focus-visible:ring-1 focus-visible:ring-ring"
      />
      {localValue && (
        <button
          onClick={handleClear}
          aria-label={t.clear}
          className="absolute end-2.5 top-1/2 -translate-y-1/2 text-muted-foreground hover:text-foreground"
        >
          <X className="h-3.5 w-3.5" />
        </button>
      )}
    </div>
  );
}
